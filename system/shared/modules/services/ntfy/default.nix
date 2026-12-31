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
  cfg = config.mettavi.system.services.ntfy;
  ntfySecrets = {
    group = "${username}";
    mode = "0440";
    owner = "root";
    sopsFile = "${secrets_path}/secrets/apps/ntfy.yaml";
  };
in
{
  options.mettavi.system.services.ntfy = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Enable self-hosted ntfy push notification server";
    };
    baseUrl = mkOption {
      type = types.str;
      default = "https://ntfy.${inputs.secrets.domain.primary}";
      description = "Public base URL for ntfy (fronted by Pangolin)";
    };
    port = mkOption {
      type = types.port;
      default = 2586;
      description = "Local listening port for ntfy-sh";
    };
    alertsTopic = mkOption {
      type = types.str;
      default = "alerts";
      description = "ntfy topic name for systemd service failure alerts";
    };
    onFailureUnits = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "List of systemd service names (without .service suffix) to attach notify-failure@ to";
    };
  };

  config = mkIf cfg.enable {
    services.ntfy-sh = {
      enable = true;
      environmentFile = config.sops.secrets."users/${username}/ntfy/ntfy-${hostname}.env".path;
      # writes to /etc/ntfy/server.yml
      settings = {
        base-url = cfg.baseUrl;
        enable-login = true; # Shows a clean login prompt in the web UI after passing Pangolin SSO
        enable-signup = false; # Ensures no one can self-register accounts
        keepalive-interval = "45s";
        listen-http = "127.0.0.1:${toString cfg.port}";
        behind-proxy = true;
        auth-file = "/var/lib/ntfy-sh/user.db";
        auth-default-access = "deny-all";
        cache-file = "/var/lib/ntfy-sh/cache.db";
        cache-duration = "72h";
        attachment-cache-dir = "/var/lib/ntfy-sh/attachments";
      };
    };

    sops.secrets = {
      # Store the ntfy publish token in sops-nix so systemd units can authenticate
      "users/${username}/ntfy/ntfy-token-${hostname}.key" = ntfySecrets;
      "users/${username}/ntfy/ntfy-${hostname}.env" = ntfySecrets;
    };

    systemd.services = mkMerge [
      {
        "notify-failure@" = {
          # '%i' is the hostname
          description = "Send ntfy failure alert for %i";
          path = with pkgs; [
            coreutils
            curl
            systemd
          ];
          serviceConfig = {
            Type = "oneshot";
            User = "root";
          };
          scriptArgs = "%i";
          script = ''
            UNIT="$1"
            TOKEN=$(tr -d '\n' < ${
              config.sops.secrets."users/${username}/ntfy/ntfy-token-${hostname}.key".path
            })
            LOGS=$(journalctl -u "$UNIT" -n 25 --no-pager -o cat | sed 's/\x1b\[[0-9;]*m//g')

            ${pkgs.curl}/bin/curl -fsS \
              -H "Authorization: Bearer $TOKEN" \
              -H "Title: Service Failed on ${hostname}: $UNIT" \
              -H "Priority: high" \
              -H "Tags: rotating_light,warning" \
              -d "$LOGS" \
              "http://127.0.0.1:${toString cfg.port}/${cfg.alertsTopic}"
          '';
        };
      }

      # Automatically attach OnFailure = [ "notify-failure@%n.service" ] to every unit listed in the host config
      (genAttrs cfg.onFailureUnits (_: {
        # '%n' inserts the name of the systemd unit
        unitConfig.OnFailure = [ "notify-failure@%n.service" ];
      }))
    ];
  };
}
