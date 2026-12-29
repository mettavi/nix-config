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
  cfg = config.mettavi.system.services.newt;
  baseDomain = inputs.secrets.domain.primary;
  format = pkgs.formats.yaml { };
  blueprint-file = format.generate "blueprint.yml" config.services.newt.blueprint;
  # configure a friendly name for the main site in pangolin
  siteId = "services";
in
{
  options.mettavi.system.services.newt = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Install and set up the Newt tunnel client connecting this host to Pangolin";
    };
  };

  config = mkIf cfg.enable {
    sops.secrets."users/${username}/newt.env" = {
      sopsFile = "${secrets_path}/secrets/hosts/${hostname}.yaml";
    };

    services.newt = {
      enable = true;
      # upgrade newt from unstable to prevent a serialization db mismatch with pangolin
      package = inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.fosrl-newt;
      # See https://docs.pangolin.net/manage/blueprints
      # NB: These do not require the integration API to be enabled
      blueprint = {
        public-resources = {
          bookorbit = mkIf config.mettavi.system.services.bookorbit.enable {
            name = "BookOrbit";
            enabled = true;
            full-domain = "books.${baseDomain}";
            mode = "http";
            ssl = true;
            auth = {
              sso-enabled = true;
              # NB: the admin user is added automatically
              # sso-users = [ ];
            };
            rules = [
              {
                enabled = true;
                action = "allow";
                match = "path";
                value = "/api/v1/koreader/*";
                priority = 1;
              }
              {
                enabled = true;
                action = "allow";
                match = "path";
                value = "/api/v1/opds*";
                priority = 2;
              }
            ];
            targets = [
              {
                enabled = true;
                site = "${siteId}";
                forward-identity-headers = true;
                hostname = "127.0.0.1";
                method = "http";
                port = 3000;
                priority = 100;
                healthcheck = {
                  hostname = "127.0.0.1";
                  port = 3000;
                  path = "/";
                  scheme = "http";
                  mode = "http";
                  interval = 5;
                  unhealthy-interval = 30;
                  timeout = 5;
                  follow-redirects = true;
                  method = "GET";
                  healthy-threshold = 1;
                  unhealthy-threshold = 1;
                };
              }
            ];
          };
          immich = mkIf config.mettavi.system.services.immich.enable {
            name = "Immich";
            enabled = true;
            full-domain = "photos.${baseDomain}";
            mode = "http";
            ssl = true;
            auth = {
              sso-enabled = true;
              # NB: the admin user is added automatically
              # sso-users = [ ];
            };
            targets = [
              {
                enabled = true;
                site = "${siteId}";
                hostname = "127.0.0.1";
                method = "http";
                port = 2283;
                priority = 100;
                healthcheck = {
                  enabled = true;
                  hostname = "127.0.0.1";
                  port = 2283;
                  path = "/";
                  scheme = "http";
                  mode = "http";
                  interval = 5;
                  unhealthy-interval = 30;
                  timeout = 5;
                  follow-redirects = true;
                  method = "GET";
                  healthy-threshold = 1;
                  unhealthy-threshold = 1;
                };
              }
            ];
          };
          ntfy = mkIf config.mettavi.system.services.ntfy.enable {
            name = "Ntfy";
            enabled = true;
            full-domain = "ntfy.${baseDomain}";
            mode = "http";
            ssl = true;
            auth = {
              sso-enabled = false;
            };
            targets = [
              {
                enabled = true;
                site = "${siteId}";
                hostname = "127.0.0.1";
                method = "http";
                port = 2586;
                priority = 100;
                healthcheck = {
                  enabled = true;
                  hostname = "127.0.0.1";
                  port = 2283;
                  path = "/";
                  scheme = "http";
                  mode = "http";
                  interval = 5;
                  unhealthy-interval = 30;
                  timeout = 5;
                  follow-redirects = true;
                  method = "GET";
                  healthy-threshold = 1;
                  unhealthy-threshold = 1;
                };
              }
            ];
          };
          # example = {
          #   name = "Vaultwarden";
          #   mode = "http";
          #   "full-domain" = "vault.${baseDomain}";
          #   targets = [
          #     {
          #       hostname = "127.0.0.1";
          #       port = config.services.vaultwarden.config.ROCKET_PORT;
          #       method = "http";
          #     }
          #   ];
          # };
        };
        private-resources = {
          syncthing-gui = {
            enabled = true;
            mode = "http";
            name = "Syncthing-GUI";
            destination = "127.0.0.1";
            destination-port = 8384;
            full-domain = "sync.${baseDomain}";
            scheme = "http";
            sites = [ "${siteId}" ];
            ssl = true;
            # AUTHENTICATION
            # the admin role is not valid here
            roles = [ "Member" ];
            machines = [ "similar-ichthyophis-mindanaoensis" ]; # Oona machine
            # NB: the admin user is added automatically
            # users = [ ];
          };
          syncthing-sync = {
            enabled = true;
            mode = "host";
            name = "Syncthing-Sync";
            # Set a clear private DNS alias for the data stream
            alias = "data.syncthing.mettavi.cloud";
            destination = "127.0.0.1";
            disable-icmp = false;
            sites = [ "${siteId}" ];
            tcp-ports = "22000";
            udp-ports = "22000";
            # AUTHENTICATION
            machines = [ "similar-ichthyophis-mindanaoensis" ]; # Oona machine
            # NB: the admin user is added automatically
            # users = [ ];
          };
          vaultwarden = {
            enabled = true;
            name = "Vaultwarden";
            destination = "127.0.0.1";
            destination-port = 8222;
            full-domain = "vault.${baseDomain}";
            mode = "http";
            scheme = "http";
            sites = [ "${siteId}" ];
            ssl = true;
            # AUTHENTICATION
            # Oona machine
            machines = [ "similar-ichthyophis-mindanaoensis" ];
            # NB: the admin user is added automatically
            # users = [ ];
          };
          webdav = {
            enabled = true;
            name = "WebDAV Server";
            destination = "127.0.0.1";
            destination-port = 6065;
            full-domain = "webdav.${baseDomain}";
            mode = "http";
            # roles = [ "Member" ]; # Optional: use roles instead of or alongside users
            scheme = "http";
            sites = [ "${siteId}" ];
            # Serves the private domain over TLS (requires a domain configured in Pangolin)
            ssl = true;
            # AUTHENTICATION
            # Oona machine
            machines = [ "similar-ichthyophis-mindanaoensis" ];
            # Grant access to your Pangolin user(s) or role(s)
            # NB: the admin user is added automatically
            # users = [ ];
          };
        };
        sites = {
          ${siteId} = {
            name = "Services";
            docker-socket-enabled = true;
          };
        };
      };

      # NEWT_ID and NEWT_SECRET live here, never in settings/CLI args or the Nix store
      environmentFile = config.sops.secrets."users/${username}/newt.env".path;

      settings = {
        endpoint = "https://pangolin.${baseDomain}";
        # log-level = "DEBUG";
        provisioning-blueprint-file = "${blueprint-file}";
      };
    };
  };
}
