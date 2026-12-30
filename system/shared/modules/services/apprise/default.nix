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

    systemd.services.system-health-digest = {
      description = "Send weekly system & Btrfs health digest via Apprise";
      after = [ "apprise.service" ];
      wants = [ "apprise.service" ];
      path = with pkgs; [
        btrfs-progs
        coreutils
        curl
        gawk
        gnused
        jq
        systemd
      ];
      serviceConfig = {
        Type = "oneshot";
        User = "root";
      };
      script = # bash
        ''
              UPTIME=$(uptime | sed 's/.*up \([^,]*\), .*/\1/')
              GENERATION=$(readlink /run/current-system | sed 's|/nix/store/||; s|-nixos-system.*||')
              FAILED=$(systemctl --failed --no-legend --plain | awk '{print $1}' | tr '\n' ' ')
              [ -z "$FAILED" ] && FAILED="none"
              BTRFS_SUMMARY=$(btrfs filesystem usage -T / 2>/dev/null | grep -E "Overall:|Device size:|Used:|Free \(estimated\):" || df -h /)

              BODY=$(cat <<EOF
          Uptime: $UPTIME
          System hash: $GENERATION
          Failed units: $FAILED

          Storage (/):
          $BTRFS_SUMMARY
          EOF
          )
              PAYLOAD=$(jq -n \
                --arg title "Weekly Health Digest (${hostname})" \
                --arg body "$BODY" \
                '{title: $title, body: $body, type: "info"}')

              curl -fsS -X POST "http://localhost:${toString cfg.port}/notify/apprise" \
                -H "Content-Type: application/json" \
                -d "$PAYLOAD"
        '';
    };

    systemd.timers.system-health-digest = {
      description = "Weekly system health digest timer";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "Sun *-*-* 09:00:00";
        Persistent = true;
        RandomizedDelaySec = "15m";
      };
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
