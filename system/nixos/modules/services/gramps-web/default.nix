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
let
  inherit (lib) mkEnableOption mkOption optionals;
  inherit (lib.types) bool str;
  cfg = config.mettavi.services.gramps-web;
in
{
  options.mettavi.services.gramps-web = {
    enable = mkEnableOption "Install and set up the gramps-web service";
    baseUrl = mkOption {
      type = str;
      default = "http://localhost";
      description = "The url where the app will be hosted";
    };
    openFirewall = mkOption {
      type = bool;
      default = false;
      description = "Whether to open the port in the firewall";
    };
  };

  config = lib.mkIf cfg.enable {

    # --- SYSTEM-LEVEL CONFIGURATIONS ---
    mettavi.system.services.podman.enable = true;
    networking.firewall.allowedTCPPorts = optionals cfg.openFirewall [ 5000 ];

    # Explicitly assign SubUID/SubGID ranges and enable linger for auto-start
    users.users."${username}" = {
      autoSubUidGidRange = true;
      linger = true;
    };

    # --- HOME MANAGER (USER-LEVEL) CONFIGURATIONS ---
    home-manager.users."${username}" =
      { config, nixosConfig, ... }:
      let
        inherit (config.virtualisation.quadlet) volumes;
        # 1. Define a standard Containerfile to build the GPU-enabled image
        # This avoids the Nix-store/FHS mismatch by using standard pip in the container.
        grampsContainerfile = pkgs.writeText "Containerfile" ''
          FROM ghcr.io/gramps-project/grampsweb:26.12.0@sha256:7fe9ca7ea7d21bbc0c59c7a20a4317c371522aae7713c6bcad5eee8d9c706b62
          # Force the container to pull down the Linux PDF thumbnail extraction binaries
          USER root
          RUN apt-get update && apt-get install -y poppler-utils ghostscript fontconfig --no-install-recommends && apt-get clean

          # Initialize the font configuration cache layer inside the container layout
          RUN fc-cache -f -v
        '';

        # 2. Extract shared configuration so both grampsweb and celery can inherit it properly
        sharedContainerEnv = {
          GRAMPSWEB_TREE = "Allen";

          # PATHS AND NETWORK DOMAIN CONFIGURATIONS
          # force the api to translate absolute desktop paths to internal app paths
          GRAMPSWEB_DATA_DIR = "/root/.gramps/grampsdb";
          GRAMPSWEB_MEDIA_BASE_DIR = "/app/media";
          # used to build links in e-mails, such as password resets
          GRAMPSWEB_BASE_URL = cfg.baseUrl;
          GRAMPSWEB_CORS_ORIGINS = "*";
          GRAMPSWEB_INDEX_DIR = "/app/indexdir";
          GRAMPSWEB_THUMBNAIL_CACHE_DIR = "/app/thumbnail_cache";

          # SYSTEM EMAIL ACCOUNT (eg. for sending password reset emails)
          GRAMPSWEB_EMAIL_HOST = "9wmsrvh2zzw2.jd2m.mail-manager-smtp.amazonaws.com";
          GRAMPSWEB_EMAIL_PORT = "587";
          GRAMPSWEB_EMAIL_USE_SSL = "false";
          GRAMPSWEB_EMAIL_USE_STARTTLS = "true";
          GRAMPSWEB_DEFAULT_FROM_EMAIL = inputs.secrets.email.cloud;

          # Database Connection Brokers
          GRAMPSWEB_CELERY_CONFIG__broker_url = "redis://grampsweb_redis:6379/0";
          GRAMPSWEB_CELERY_CONFIG__result_backend = "redis://grampsweb_redis:6379/0";
          GRAMPSWEB_RATELIMIT_STORAGE_URI = "redis://grampsweb_redis:6379/1";

          # --- CELERY WORKER OPTIMIZATIONS ---
          # Force the background worker to fetch exactly one task at a time
          GRAMPSWEB_CELERY_CONFIG__worker_prefetch_multiplier = "1";
          # Automatically recycle threads after 50 tasks to clear memory caches
          GRAMPSWEB_CELERY_CONFIG__worker_max_tasks_per_child = "50";
          GRAMPSWEB_CELERY_CONFIG__task_acks_late = "true"; # Ensure task safety if a container cycles

          # AI and LLM parameters
          # Use Podman's special DNS name to reach the host, and add /v1 for the OpenAI API format
          GRAMPSWEB_LLM_BASE_URL = "http://host.containers.internal:11434/v1";
          # This tells pydantic-ai's core router which model to launch
          GRAMPSWEB_LLM_MODEL = "ollama:qwen3:8b";

          # DIRECT ENTRYPOINT Injects the missing path token straight to the driver
          OLLAMA_BASE_URL = "http://host.containers.internal:11434/v1";

          OPENAI_API_KEY = "ollama";
        };

        sharedVolumes = [
          # 1. Mount your local host media folders (pictures and videos)
          "${config.home.homeDirectory}/media/gramps/allen/pictures:/app/media/pictures"
          "${config.home.homeDirectory}/media/gramps/allen/videos:/app/media/videos"

          # 2. BIND MOUNT THE TRUE PAPERLESS REPOSITORY DIRECTLY OVER THE DOCUMENTS DESTINATION
          # This forces all PDFs to appear inside the approved /app/media boundary!
          "/var/lib/paperless/genealogy/media/documents/archive:/app/media/documents:ro"

          "${config.xdg.configHome}/gramps-web/allen.cfg:/app/config/config.cfg"
          # Replaced raw device mounts with standard named volume references
          "${volumes.gramps_users.ref}:/app/users"
          "${volumes.gramps_index.ref}:/app/indexdir"
          "${volumes.gramps_thumb_cache.ref}:/app/thumbnail_cache"
          "${volumes.gramps_cache.ref}:/app/cache"
          "${volumes.gramps_secret.ref}:/app/secret"
          "${volumes.gramps_db.ref}:/root/.gramps/grampsdb"
          "${volumes.gramps_tmp.ref}:/tmp"
          # PERSIST THE TRUE GDK GRAPHICS WORKSPACE CACHE LOCATION
          "${volumes.gramps_home_cache.ref}:/root/.cache"
        ];
      in
      {
        imports = [ inputs.quadlet-nix.homeManagerModules.quadlet ];

        sops.secrets = {
          "users/${username}/grampsweb-${hostname}.env" = {
            sopsFile = "${secrets_path}/secrets/apps/grampsweb.yaml";
          };
        };

        virtualisation.quadlet =
          let
            inherit (config.virtualisation.quadlet) builds containers;
            mkContainer = nixosConfig.mettavi.system.services.podman.mkContainer;
          in
          {
            # Create a shared network so the containers can resolve 'grampsweb_redis'
            networks = {
              gramps_net = { };
            };

            # Define the image build process
            builds = {
              grampsweb_local = {
                buildConfig = {
                  file = grampsContainerfile.outPath;
                  tag = "grampsweb:local";
                  # Add this to force Podman to look at the config directory instead of the Nix Store
                  # contextType = "configdir";
                  retry = 10; # default is 3
                  retryDelay = "30s"; # default is 1s
                };
                serviceConfig.TimeoutStartSec = "2h";
              };
            };

            containers = {
              grampsweb = mkContainer {
                autoStart = true;
                containerConfig = {
                  # Use the image we built above
                  image = builds.grampsweb_local.ref;
                  environmentFiles = [
                    config.sops.secrets."users/${username}/grampsweb-${hostname}.env".path
                  ];
                  environments = sharedContainerEnv;
                  volumes = sharedVolumes;
                  publishPorts = [ "0.0.0.0:5000:5000" ];

                  # COMPLETELY REMOVE the networks key
                  # Use ONLY podmanArgs to pass the explicit rootless string flag
                  podmanArgs = [
                    "--network=gramps_net"
                    "--group-add=keep-groups"
                  ];

                  noNewPrivileges = true;

                  # Keep user ID mapping the same as the host to fix bind mount permissions
                  # this requires not using any privileged ports (below 1024)
                  # userns = "keep-id";
                };
                serviceConfig = {
                  Restart = "always";
                };
                unitConfig = {
                  # Ensure the image is built and redis is running first
                  After = [
                    containers.grampsweb_redis.ref
                    builds.grampsweb_local.ref
                    config.virtualisation.quadlet.networks.gramps_net.ref
                  ];
                  Requires = [
                    containers.grampsweb_redis.ref
                    builds.grampsweb_local.ref
                    config.virtualisation.quadlet.networks.gramps_net.ref
                  ];
                };
              };

              grampsweb_celery = mkContainer {
                containerConfig = {
                  image = builds.grampsweb_local.ref;
                  exec = "celery -A gramps_webapi.celery worker --loglevel=INFO --concurrency=2";
                  environmentFiles = [
                    config.sops.secrets."users/${username}/grampsweb-${hostname}.env".path
                  ];
                  environments = sharedContainerEnv;
                  volumes = sharedVolumes;

                  # Use ONLY podmanArgs here too
                  podmanArgs = [
                    "--network=gramps_net"
                    "--group-add=keep-groups"
                  ];

                };
                serviceConfig = {
                  Restart = "always";
                };
                unitConfig = {
                  After = [
                    "grampsweb.service"
                    containers.grampsweb_redis.ref
                    config.virtualisation.quadlet.networks.gramps_net.ref
                  ];
                  Requires = [
                    "grampsweb.service"
                    containers.grampsweb_redis.ref
                    config.virtualisation.quadlet.networks.gramps_net.ref
                  ];
                };
              };

              grampsweb_redis = mkContainer {
                containerConfig = {
                  image = "docker.io/valkey/valkey:9.2.2-alpine@sha256:ae04a5023e8dcdcf6aee74542ca38e1e55769bad888e7b2fb99c232b6a63b21a";

                  # COMPLETELY REMOVE the networks key
                  # Use ONLY podmanArgs to pass the explicit rootless string flag
                  podmanArgs = [ "--network=gramps_net" ];

                };
                unitConfig = {
                  # Use the direct systemd service reference generated by quadlet-nix
                  After = [ config.virtualisation.quadlet.networks.gramps_net.ref ];
                  Requires = [ config.virtualisation.quadlet.networks.gramps_net.ref ];
                };
                serviceConfig = {
                  Restart = "always";
                };
              };
            };

            # Define named volumes normally (letting Podman manage the storage backend)
            volumes = {
              gramps_users = { };
              gramps_index = { };
              gramps_thumb_cache = { };
              gramps_cache = { };
              gramps_secret = { };
              gramps_db = { };
              gramps_tmp = { };
              gramps_home_cache = { };
            };
          };
      };
  };
}
