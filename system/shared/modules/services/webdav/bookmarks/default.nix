{
  config,
  hostname,
  lib,
  ...
}:

let
  cfg = config.myServices.webdavBookmarks;
in
{
  options.myServices.webdavBookmarks = {
    enable = lib.mkEnableOption "WebDAV server for syncing bookmarks with floccus";

    address = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Listen address (use 127.0.0.1 if Pangolin/Newt tunnels locally, or your WireGuard/Tailscale IP).";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 6065;
      description = "TCP port for the WebDAV server.";
    };

    directory = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/webdav";
      description = "Root directory where bookmarks.xbel is stored.";
    };

    environmentFile = lib.mkOption {
      type = lib.types.path;
      default = config.sops.secrets."webdav-env".path;
      description = "Path to the sops-nix decrypted environment file containing WEBDAV_USER and WEBDAV_PASS.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.webdav = {
      enable = true;
      environmentFile = cfg.environmentFile;

      settings = {
        # --- Network & Storage ---
        address = cfg.address; # Upstream default: "0.0.0.0"
        port = cfg.port; # Upstream default: 6065
        prefix = "/"; # Upstream default: "/" (URL base path)
        directory = cfg.directory; # Upstream default: "."
        behindProxy = true; # Upstream default: false (trusts X-Forwarded-* headers from Traefik)

        # --- Security & Authentication ---
        auth = true; # Upstream default: true
        noPassword = false; # Upstream default: false
        permissions = "CRUD"; # Upstream default: "R" (Create, Read, Update, Delete needed by floccus)
        rulesBehavior = "overwrite"; # Upstream default: "overwrite"
        rules = [ ]; # Upstream default: []

        # --- Browser Extension Compatibility (CORS) ---
        # Required so Firefox/Brave extensions can make cross-origin WebDAV requests
        cors = {
          enabled = true; # Upstream default: false
          credentials = true; # Upstream default: false
          allowed_hosts = [ "*" ]; # Upstream default: ["*"]
          allowed_methods = [
            "GET"
            "HEAD"
            "POST"
            "PUT"
            "DELETE"
            "OPTIONS"
            "PROPFIND"
            "PROPPATCH"
            "MKCOL"
            "COPY"
            "MOVE"
            "LOCK"
            "UNLOCK"
          ];
          allowed_headers = [
            "Authorization"
            "Content-Type"
            "Depth"
            "Destination"
            "If"
            "If-Match"
            "If-None-Match"
            "If-Modified-Since"
            "Lock-Token"
            "Overwrite"
            "Timeout"
            "Translate"
          ];
          exposed_headers = [
            "DAV"
            "ETag"
            "Content-Length"
            "Content-Range"
          ];
        };

        # --- Logging & UI ---
        log = {
          format = "console"; # Upstream default: "console" ("json" also supported)
          outputs = [ "stderr" ]; # Upstream default: ["stderr"]
        };

        listing = {
          enabled = false; # Upstream default: false (disables HTML directory browsing in browsers)
        };

        # --- Users ---
        users = [
          {
            username = "{env}WEBDAV_USER";
            password = "{env}WEBDAV_PASS";
            permissions = "CRUD";
          }
        ];
      };
    };

    sops.secrets."webdav-${hostname}.env" = {
      owner = "webdav";
      group = "webdav";
      mode = "0400";
    };

    # Ensure the storage directory exists and is owned by the webdav service user
    systemd.tmpfiles.rules = [
      "d ${cfg.directory} 0750 webdav webdav -"
    ];
  };
}
