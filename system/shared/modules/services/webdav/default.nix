{
  config,
  hostname,
  lib,
  secrets_path,
  username,
  ...
}:

let
  cfg = config.mettavi.system.services.webdav;
  # Submodule defining each isolated WebDAV app/user
  userSubmodule = lib.types.submodule (
    { name, ... }: {
      options = {
        usernameEnvVar = lib.mkOption {
          type = lib.types.str;
          default = "WEBDAV_${lib.toUpper name}_USER";
          description = "Environment variable name in environmentFile holding the username.";
        };

        passwordEnvVar = lib.mkOption {
          type = lib.types.str;
          default = "WEBDAV_${lib.toUpper name}_PASS";
          description = "Environment variable name in environmentFile holding the password.";
        };

        subDirectory = lib.mkOption {
          type = lib.types.str;
          default = name;
          description = "Subdirectory name under baseDirectory isolated to this user.";
        };

        permissions = lib.mkOption {
          type = lib.types.str;
          default = "CRUD";
          description = "WebDAV permissions for this user (C=Create, R=Read, U=Update, D=Delete).";
        };
      };
    }
  );
in
{
  options.mettavi.system.services.webdav = {
    enable = lib.mkEnableOption "Multi-app WebDAV server";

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

    baseDirectory = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/webdav";
      description = "Base storage directory containing isolated per-app subdirectories.";
    };

    environmentFile = lib.mkOption {
      type = lib.types.path;
      default = config.sops.secrets."users/${username}/webdav-${hostname}.env".path;
      description = "Path to the sops-nix decrypted environment file containing WEBDAV_USER and WEBDAV_PASS.";
    };

    users = lib.mkOption {
      type = lib.types.attrsOf userSubmodule;
      default = { };
      description = "Isolated WebDAV users/apps, each scoped to its own subdirectory.";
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
        directory = cfg.baseDirectory; # Fallback root if a user doesn't specify one
        behindProxy = true; # Upstream default: false (trusts X-Forwarded-* headers from Traefik)

        # --- Security & Authentication ---
        auth = true; # Upstream default: true
        noPassword = false; # Upstream default: false
        permissions = "none"; # Deny root access by default; grant per-user below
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

        # --- Dynamically Generated Users ---
        users = lib.mapAttrsToList (_name: userCfg: {
          username = "{env}${userCfg.usernameEnvVar}";
          password = "{env}${userCfg.passwordEnvVar}";
          directory = "${cfg.baseDirectory}/${userCfg.subDirectory}";
          permissions = userCfg.permissions;
        }) cfg.users;
      };
    };

    sops.secrets."users/${username}/webdav-${hostname}.env" = {
      owner = "webdav";
      group = "webdav";
      mode = "0400";
      sopsFile = "${secrets_path}/secrets/hosts/${hostname}.yaml";
    };

    # Automatically create the base directory and every user's isolated subdirectory
    systemd.tmpfiles.rules = [
      "d ${cfg.baseDirectory} 0750 webdav webdav -"
    ]
    ++ lib.mapAttrsToList (
      _name: userCfg: "d ${cfg.baseDirectory}/${userCfg.subDirectory} 0750 webdav webdav -"
    ) cfg.users;
  };
}
