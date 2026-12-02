{
  config,
  hostname,
  lib,
  secrets_path,
  username,
  ...
}:
let
  inherit (lib)
    mkOption
    mkIf
    ;
  inherit (lib.types) bool str;
  cfg = config.mettavi.system.services.pocketId;
in
{
  options.mettavi.system.services.pocketId = {
    enable = mkOption {
      type = bool;
      default = false;
      description = "Install and set up Pocket ID, an Open ID Connector based on passkeys ";
    };
    appUrl = mkOption {
      type = str;
      default = "http://localhost:1411";
      description = "The url where the app will be hosted";
    };
  };

  config = mkIf cfg.enable {
    services.pocket-id = {
      enable = true;
      credentials = {
        ENCRYPTION_KEY = config.sops.secrets."users/${username}/pocketId-${hostname}.key".path;
      };
      dataDir = "/var/lib/pocket-id"; # default /var/lib/pocket-id
      settings = {
        # <https://pocket-id.org/docs/configuration/environment-variables>
        ANALYTICS_DISABLED = false;
        APP_URL = cfg.appUrl;
        # Point directly to the .mmdb file managed by the host's GeoIP service
        GEOLITE_DB_PATH = "/var/lib/GeoIP/GeoLite2-City.mmdb";
        # Bind to 0.0.0.0 so containerized Traefik can reach it via host.containers.internal
        # (Ensure TCP 1411 is NOT open in networking.firewall.allowedTCPPorts)
        HOST = "0.0.0.0";
        LOG_LEVEL = "info"; # debug, info, warn or error
        PORT = 1411;
        TRUST_PROXY = true;
        UI_CONFIG_DISABLED = false;
      };
      user = "pocket-id"; # default user/group is pocket-id
      group = "pocket-id";
    };

    sops.secrets."users/${username}/pocketId-${hostname}.key" = {
      sopsFile = "${secrets_path}/secrets/hosts/${hostname}.yaml";
      owner = config.services.pocket-id.user;
    };
  };
}
