# system/nixos/modules/services/apprise/default.nix
{
  config,
  hostname,
  lib,
  pkgs,
  username,
  ...
}:
with lib;
let
  cfg = config.mettavi.system.services.apprise;
  mkContainer = config.mettavi.system.services.podman.mkContainer;
  ntfyCfg = config.mettavi.system.services.ntfy;
in
{
  options.mettavi.system.services.apprise = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Enable local Apprise API container forwarding alerts to ntfy";
    };
    port = mkOption {
      type = types.port;
      default = 8000;
      description = "Localhost port for Apprise API";
    };
    defaultTopic = mkOption {
      type = types.str;
      default = "apps";
      description = "Default ntfy topic for Apprise-forwarded app notifications";
    };
  };

  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = ntfyCfg.enable;
        message = "mettavi.system.services.apprise requires mettavi.system.services.ntfy.enable = true";
      }
    ];

    mettavi.system.services.podman.enable = true;

    # Generate /run/apprise/apprise.yml dynamically with your SOPS ntfy token
    systemd.services.apprise-config = {
      description = "Render Apprise configuration with ntfy bearer token";
      wantedBy = [ "multi-user.target" ];
      before = [ "apprise.service" ];
      path = [ pkgs.coreutils ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
            install -d -m 0700 /run/apprise
            TOKEN=$(tr -d '\n' < ${
              config.sops.secrets."users/${username}/ntfy/ntfy-token-${hostname}.key".path
            })
            cat > /run/apprise/apprise.yml <<EOF
        urls:
          - ntfy://127.0.0.1:${toString ntfyCfg.port}/${cfg.defaultTopic}?token=$TOKEN
        EOF
            chmod 0600 /run/apprise/apprise.yml
      '';
    };

    systemd.tmpfiles.rules = [ "d /var/lib/apprise 0755 root root -" ];

    virtualisation.quadlet = {
      containers = {
        apprise = mkContainer {
          autoStart = true;
          containerConfig = {
            autoUpdate = "registry";
            environments = {
              APPRISE_STATELESS_STORAGE = "no";
            };
            image = "docker.io/caronc/apprise:2.4.0@sha256:f45f635d939ec647b5f99a410020ee8fc17eea122290137072d3b5825af0703f";
            podmanArgs = [ "--network=host" ];
            volumes = [
              "/var/lib/apprise:/config"
            ];
          };
          serviceConfig = {
            ExecStartPost = pkgs.writeShellScript "apprise-register" ''
              for i in $(seq 1 30); do
                if ${pkgs.curl}/bin/curl -fsS http://localhost:${toString cfg.port}/status >/dev/null 2>&1; then
                  ${pkgs.curl}/bin/curl -fsS -X POST http://localhost:${toString cfg.port}/add/apprise \
                    -H "Content-Type: application/json" \
                    -d "$(${pkgs.jq}/bin/jq -Rs '{format: "yaml", config: .}' < /run/apprise/apprise.yml)"
                  exit 0
                fi
                sleep 1
              done
              exit 1
            '';
          };
          unitConfig = {
            After = [
              "apprise-config.service"
              "ntfy-sh.service"
            ];
            Requires = [
              "apprise-config.service"
            ];
            OnFailure = [ "notify-failure@%n.service" ];
          };
        };
      };
    };
  };
}
