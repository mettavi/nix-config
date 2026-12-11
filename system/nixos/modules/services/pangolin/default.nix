{
  config,
  hostname,
  inputs,
  lib,
  pkgs,
  secrets_path,
  username,
  ...
}:
with lib;
let
  cfg = config.mettavi.system.services.pangolin;
  hostSecrets.sopsFile = "${secrets_path}/secrets/hosts/${hostname}.yaml";
in
{
  options.mettavi.system.services.pangolin = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Install and set up pangolin";
    };
    baseDomain = mkOption {
      type = types.str;
      default = inputs.secrets.domain.primary;
      description = "The main domain for the pangolin stack";
    };
  };

  config = mkIf cfg.enable {
    # to enable and configure generic podman settings
    mettavi.system.services.podman.enable = true;

    # Traffic boundaries for Controller and WireGuard Core
    networking.firewall.allowedTCPPorts = [
      80
      443
    ];
    networking.firewall.allowedUDPPorts = [
      443 # for HTTP/3
      21820
      51820
    ];

    # create directories required by pangolin
    systemd.tmpfiles.rules =
      let
        pangolinConfigHome = "${config.users.users.${username}.home}/.config/containers/systemd/config";
      in
      [
        # type path mode user group (expiry) (argument)
        "d ${pangolinConfigHome}/db 0755 ${username} users -"
        "d ${pangolinConfigHome}/letsencrypt 0755 ${username} users -"
        "f ${pangolinConfigHome}/letsencrypt/acme.json 0600 ${username} users - {}"
        "d ${pangolinConfigHome}/traefik/logs 0755 ${username} users -"
        "z /var/lib/GeoIP 0755 - - -"
        "Z /var/lib/GeoIP/*.mmdb 0644 - - -"
      ];

    # enable lingering so that services stay up after logging out
    users.users."${username}" = {
      linger = true;
    };

    home-manager.users.${username} =
      {
        config,
        lib,
        nixosConfig,
        ...
      }:
      let
        configHome = "${config.xdg.configHome}/containers/systemd/config";
        crowdsec = nixosConfig.mettavi.system.services.crowdsec;
        geoIPUpdate = nixosConfig.mettavi.system.services.geoipupdate;
        pangolinConfigAttrs = {
          app = {
            dashboard_url = "https://pangolin.${cfg.baseDomain}";
            log_level = "info";
            telemetry = {
              anonymous_usage = true;
            };
          };
          domains = {
            domain1 = {
              base_domain = cfg.baseDomain;
              cert_resolver = "letsencrypt";
              prefer_wildcard_cert = true;
            };
          };
          email = {
            smtp_host = "9wmsrvh2zzw2.jd2m.mail-manager-smtp.amazonaws.com";
            smtp_port = 587;
            smtp_secure = true;
            no_reply = inputs.secrets.email.cloud;
          };
          gerbil = {
            start_port = 51820;
            base_endpoint = "pangolin.${cfg.baseDomain}";
          };
          server = {
            cors = {
              origins = [ "https://pangolin.${cfg.baseDomain}" ];
              methods = [
                "GET"
                "POST"
                "PUT"
                "DELETE"
                "PATCH"
              ];
              allowed_headers = [
                "X-CSRF-Token"
                "Content-Type"
              ];
              credentials = false;
            };
            integration_port = 3003;
            maxmind_db_path = if geoIPUpdate.enable then "/var/lib/GeoIP/GeoLite2-Country.mmdb" else "";
          };
          flags = {
            # provides programmatic access to Pangolin functionality
            enable_integration_api = true;
            require_email_verification = true;
            # this is required for the initial admin setup
            disable_signup_without_invite = true;
            disable_user_create_org = false;
            allow_raw_resources = true;
          };
        };

        traefikStaticConfigAttrs = {
          api = {
            dashboard = true;
            # Access the Traefik dashboard on <Traefik IP>:8080 of your server
            insecure = true;
          };
          certificatesResolvers = {
            letsencrypt = {
              acme = {
                caServer = "https://acme-v02.api.letsencrypt.org/directory";
                email = inputs.secrets.email.personal;
                storage = "/letsencrypt/acme.json";
                # required for wildcard certs, see https://docs.pangolin.net/self-host/advanced/wild-card-domains
                dnsChallenge = {
                  propagation = {
                    delayBeforeChecks = "60s";
                    disableChecks = true;
                  };
                  provider = "cloudflare";
                  # prevent Traefik from trying to query DNS resolvers, avoiding local timeouts
                  resolvers = [
                    "1.1.1.1:53"
                    "1.0.0.1:53"
                  ];
                };
              };
            };
          };
          entryPoints = {
            web = {
              address = ":80";
              http = {
                redirections = {
                  entrypoint = {
                    to = "websecure";
                    scheme = "https";
                  };
                };
              };
            };
            websecure = {
              address = ":443";
              http = {
                encodedCharacters = {
                  allowEncodedQuestionMark = true;
                  allowEncodedSlash = true;
                };
                tls = {
                  certResolver = "letsencrypt";
                };
              };
              # Uncomment to enable HTTP/3. You must also expose 443/udp in services.pod.
              http3 = {
                advertisedPort = 443;
              };
              transport = {
                respondingTimeouts = {
                  readTimeout = "30m";
                };
              };
            };
          };
          # includes local plugins that can be used without publishing them to the Traefik plugin catalog
          experimental = {
            plugins = {
              badger = {
                moduleName = "github.com/fosrl/badger";
                version = "v1.8.0";
              };
            }
            # NB:use 'optionalAttrs'; 'mkIf' doesn’t stop “option does not exist” errors
            // lib.optionalAttrs crowdsec.enable {
              bouncer = {
                moduleName = "github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin";
                version = "v1.8.4";
              };
            };
          };
          # log for analyzing traffic and debugging requests
          accessLog = {
            filePath = "/var/log/traefik/access.log";
            format = "json";
          };
          # log for monitoring the proxy's operation
          log = {
            compress = true;
            level = "INFO";
            format = "common";
            maxAge = 3;
            maxBackups = 3;
            maxSize = 100;
          };
          ping = {
            entryPoint = "web";
          };
          providers = {
            file = {
              filename = "/etc/traefik/dynamic_config.yml";
            };
            http = {
              endpoint = "http://localhost:3001/api/v1/traefik-config";
              pollInterval = "5s";
            };
          };
          serversTransport = {
            insecureSkipVerify = true;
          };
        };

        traefikDynamicConfigAttrs = {
          http = {
            middlewares = {
              badger = {
                plugin = {
                  badger = {
                    disableForwardAuth = true;
                  };
                };
              };
            }
            // lib.optionalAttrs crowdsec.enable {
              crowdsec = {
                plugin = {
                  bouncer = {
                    enabled = true;
                    # recommended: syncs the ban list every 60s, fastest per-request path
                    crowdsecMode = "stream";
                    crowdsecLapiScheme = "http";
                    # reaches the host via pasta's loopback passthrough
                    # crowdsecLapiHost = "127.0.0.1:8085";
                    crowdsecLapiHost = "host.containers.internal:8085";
                    crowdsecLapiKeyFile = "/etc/traefik/traefik-bouncer.key";
                  };
                };
              };
            };
            routers = {
              api-router = {
                entryPoints = [ "websecure" ];
                middlewares =
                  if crowdsec.enable then
                    [
                      "badger"
                      "crowdsec"
                    ]
                  else
                    [ "badger" ];
                rule = "Host(`pangolin.${cfg.baseDomain}`) && PathPrefix(`/api/v1`)";
                service = "api-service";
                tls = {
                  certResolver = "letsencrypt";
                };
              };
              int-api-router = {
                entryPoints = [ "websecure" ];
                middlewares =
                  if crowdsec.enable then
                    [
                      "badger"
                      "crowdsec"
                    ]
                  else
                    [ "badger" ];
                rule = "Host(`api.${cfg.baseDomain}`)";
                service = "int-api-service";
                tls = {
                  certResolver = "letsencrypt";
                };
              };
              next-router = {
                entryPoints = [ "websecure" ];
                middlewares =
                  if crowdsec.enable then
                    [
                      "badger"
                      "crowdsec"
                    ]
                  else
                    [ "badger" ];
                rule = "Host(`pangolin.${cfg.baseDomain}`) && !PathPrefix(`/api/v1`)";
                service = "next-service";
                tls = {
                  certResolver = "letsencrypt";
                  domains = [
                    {
                      main = cfg.baseDomain;
                      sans = [ "*.${cfg.baseDomain}" ];
                    }
                  ];
                };
              };
              pocket-id-router = {
                entryPoints = [ "websecure" ];
                middlewares =
                  if crowdsec.enable then
                    [
                      "badger"
                      "crowdsec"
                    ]
                  else
                    [ "badger" ];
                rule = "Host(`id.${cfg.baseDomain}`)";
                service = "pocket-id-service";
                tls = {
                  certResolver = "letsencrypt";
                };
              };
              ws-router = {
                entryPoints = [ "websecure" ];
                middlewares =
                  if crowdsec.enable then
                    [
                      "badger"
                      "crowdsec"
                    ]
                  else
                    [ "badger" ];
                rule = "Host(`pangolin.${cfg.baseDomain}`)";
                service = "api-service";
                tls = {
                  certResolver = "letsencrypt";
                };
              };
            };
            services = {
              # the REST API
              api-service = {
                loadBalancer = {
                  servers = [
                    { url = "http://localhost:3000"; }
                  ];
                };
              };
              # the integration API
              int-api-service = {
                loadBalancer = {
                  servers = [
                    # localhost, not "pangolin:3003" — matches your existing services, since containers share the pod's network namespace
                    { url = "http://localhost:3003"; }
                  ];
                };
              };
              # the pangolin web interface (written in next js)
              next-service = {
                loadBalancer = {
                  servers = [
                    { url = "http://localhost:3002"; }
                  ];
                };
              };
              pocket-id-service = {
                loadBalancer = {
                  servers = [
                    # Matches how your crowdsec bouncer reaches the NixOS host
                    { url = "http://host.containers.internal:1411"; }
                  ];
                };
              };
            };
            # if the tcp is not being used, the config below will cause an error
            # tcp = {
            #   serversTransports = {
            #     pp-transport-v1 = {
            #       proxyProtocol = {
            #         version = 1;
            #       };
            #     };
            #     pp-transport-v2 = {
            #       proxyProtocol = {
            #         version = 2;
            #       };
            #     };
            #   };
            # };
          };
        };
      in
      {
        imports = [ inputs.quadlet-nix.homeManagerModules.quadlet ];

        # config.yml is now written by home.activation.pangolinConfig below,
        # NOT declared here — quadlet bind-mounts preserve symlinks, and a
        # /nix/store symlink is unreadable inside the container's mount namespace.
        home.activation.pangolinConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          install -m644 ${
            (pkgs.formats.yaml { }).generate "pangolin-config.yml" pangolinConfigAttrs
          } "${configHome}/config.yml"
        '';

        home.activation.traefikStaticConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          install -m644 ${
            (pkgs.formats.yaml { }).generate "traefik_config.yml" traefikStaticConfigAttrs
          } "${configHome}/traefik/traefik_config.yml"
        '';

        home.activation.traefikDynamicConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          install -m644 ${
            (pkgs.formats.yaml { }).generate "dynamic_config.yml" traefikDynamicConfigAttrs
          } "${configHome}/traefik/dynamic_config.yml"
        '';

        sops.secrets = {
          # generate with `crowdsec cscli bouncers add myBouncerName`
          "users/${username}/traefik-bouncer.key" = hostSecrets;
          "users/${username}/pangolin.env" = hostSecrets;
          "users/${username}/traefik.env" = hostSecrets;
        };

        virtualisation.quadlet = {
          containers = {
            pangolin = {
              autoStart = "default.target";
              containerConfig = {
                # "ee" is the enterprise edition (free for personal use)
                image = "docker.io/fosrl/pangolin:ee-1.27.2@sha256:63229afbc12b6977082810d63d602fe524b908a24f80d54c3dfd98f7641d6778";
                # use the renovate GitHub workflow to check for version updates
                # autoUpdate = "registry";
                environments = {
                  PANGOLIN_DOMAIN = "https://pangolin.${cfg.baseDomain}";
                  DB_TYPE = "sqlite";
                };
                environmentFiles = [
                  config.sops.secrets."users/${username}/pangolin.env".path
                ];
                healthCmd = "curl -f http://localhost:3001/api/v1/";
                healthInterval = "10s";
                healthRetries = 15;
                healthTimeout = "10s";
                notify = "healthy";
                pod = "services.pod";
                volumes = [
                  "${configHome}:/app/config"
                  "${configHome}/letsencrypt:/app/config/letsencrypt:ro"
                  "/var/lib/GeoIP:/var/lib/GeoIP:ro"
                ];
              };
              serviceConfig = {
                Restart = "always";
              };
            };
            gerbil = {
              autoStart = "default.target";
              containerConfig = {
                addCapabilities = [
                  "NET_ADMIN"
                  "SYS_MODULE"
                ];
                exec = [
                  "--reachableAt=http://localhost:3004"
                  "--generateAndSaveKeyTo=/var/config/key"
                  "--remoteConfig=http://localhost:3001/api/v1/"
                ];
                image = "docker.io/fosrl/gerbil:1.6.0@sha256:420f5210b6d1a6d3035f15c3938b5289fee5aeff51ffdcb9b217838338908885";
                pod = "services.pod";
                volumes = [
                  "${configHome}:/var/config"
                ];
              };
              serviceConfig = {
                Restart = "always";
              };
              unitConfig = {
                After = [ "pangolin.service" ];
                Requires = [ "pangolin.service" ];
              };
            };
            traefik = {
              autoStart = "default.target";
              containerConfig = {
                environmentFiles = [
                  config.sops.secrets."users/${username}/traefik.env".path
                ];
                exec = "--configFile=/etc/traefik/traefik_config.yml";
                image = "docker.io/traefik:v3.8.0@sha256:00c9734983e74ae35a1fc18eaee9e9da13f3dde95c4e45b3b8c3b60e0dbd2d17";
                pod = "services.pod";
                volumes = [
                  "${configHome}/traefik:/etc/traefik:ro"
                  "${configHome}/letsencrypt:/letsencrypt"
                  "/var/log/traefik:/var/log/traefik"
                  # NB: do not use a symlink (path=... in sops) because the container cannot see the nix store
                  "${
                    config.sops.secrets."users/${username}/traefik-bouncer.key".path
                  }:/etc/traefik/traefik-bouncer.key:ro"
                ];
              };
              serviceConfig = {
                Restart = "always";
              };
              unitConfig = {
                After = [
                  "pangolin.service"
                ];
                Requires = [
                  "pangolin.service"
                ];
              };
            };
          };
          pods = {
            services = {
              autoStart = "default.target";
              podConfig = {
                networks = [ "pasta" ];
                publishPorts = [
                  "80:80"
                  "443:443"
                  # uncomment if you enable HTTP/3 in Traefik
                  "443:443/udp"
                  "21820:21820/udp"
                  "51820:51820/udp"
                ];
              };
              serviceConfig = {
                Restart = "always";
              };
              unitConfig = {
                Description = "Pangolin Pod";
                After = [ "network-online.target" ];
                Wants = [ "network-online.target" ];
              };
            };
          };
        };
      };
  };
}
