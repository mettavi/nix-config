{
  config,
  lib,
  pkgs,
  secrets_path,
  username,
  ...
}:
with lib;
with lib.types;
let
  cfg = config.mettavi.system.services.immich;
  immichSecrets = {
    sopsFile = "${secrets_path}/secrets/apps/immich.yaml";
    owner = "${config.services.immich.user}";
  };
in
{
  options.mettavi.system.services.immich = {
    enable = mkEnableOption "Install and configure immich for photos";
    openFwPort = mkOption {
      type = bool;
      default = false;
      description = "Whether to open the port in the firewall";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      immich-cli
      # immich-go # tool for bulk-uploads
    ];

    # add the immich database to the postgresqlBackup module
    services.postgresqlBackup.databases = [
      "immich"
    ];

    services.immich = {
      enable = true;
      user = "immich";
      group = "immich";
      # null gives access to all devices, or restrict like [ "/dev/dri/renderD128" ]
      accelerationDevices = null;
      database = {
        # enable the postgres db
        enable = true;
        createDB = true;
        # url or unix socket path
        host = "/run/postgresql";
        name = "immich";
        port = 5432;
        user = "immich";
      };
      environment = {
        # the location inside the CONTAINER (do NOT set this value in the NixOS module)
        # IMMICH_CONFIG_FILE = "/run/immich/config.json";
        IMMICH_LOG_LEVEL = "log"; # verbose, debug, log, warn, error
      };
      # localhost or 0.0.0.0 for unrestricted
      host = "0.0.0.0";
      # to detect faces and search for objects (uses port 3003)
      machine-learning = {
        enable = true;
        environment = {
          MACHINE_LEARNING_MODEL_TTL = "600";
        };
      };
      # sets IMMICH_MEDIA_LOCATION variable
      mediaLocation = "/var/lib/immich";
      openFirewall = cfg.openFwPort;
      port = 2283;
      redis.enable = true;
      # eg. file containing eg. DB_PASSWORD=<pass>, IMMICH_API_KEY=<key>
      # secretsFile = config.sops.secrets."users/${username}/immich.env".path;
      # The config file is written to /run/immich/config.json.
      # NB: Setting this value to null allows configuring Immich in the web interface.
      settings = {
        # immich has replaced pg_dumpall with pg_dump for the auto-backup,
        # see https://github.com/immich-app/immich/pull/23978
        backup = {
          database = {
            cronExpression = "0 02 * * *";
            enabled = false;
            keepLastAmount = 14;
          };
        };
        ffmpeg = {
          accel = "nvenc";
          accelDecode = true;
          acceptedAudioCodecs = [
            "aac"
            "mp3"
            "opus"
          ];
          acceptedContainers = [
            "mov"
            "ogg"
            "webm"
          ];
          acceptedVideoCodecs = [
            "h264"
          ];
          bframes = "-1";
          cqMode = "auto";
          crf = 23;
          gopSize = 0;
          maxBitrate = "0";
          preferredHwDevice = "auto";
          preset = "fast";
          refs = 0;
          targetAudioCodec = "aac";
          targetResolution = "720";
          targetVideoCodec = "h264";
          temporalAQ = true;
          threads = 0;
          tonemap = "hable";
          transcode = "required";
          twoPass = true;
        };
        image = {
          colorspace = "p3";
          extractEmbedded = false;
          fullsize = {
            enabled = false;
            format = "jpeg";
            progressive = false;
            quality = 80;
          };
          preview = {
            format = "jpeg";
            progressive = false;
            quality = 80;
            size = 1440;
          };
          thumbnail = {
            format = "webp";
            progressive = false;
            quality = 80;
            size = 250;
          };
        };
        job = {
          backgroundTask = {
            concurrency = 5;
          };
          editor = {
            concurrency = 2;
          };
          faceDetection = {
            concurrency = 2;
          };
          library = {
            concurrency = 5;
          };
          metadataExtraction = {
            concurrency = 5;
          };
          migration = {
            concurrency = 5;
          };
          notifications = {
            concurrency = 5;
          };
          ocr = {
            concurrency = 1;
          };
          search = {
            concurrency = 5;
          };
          sidecar = {
            concurrency = 5;
          };
          smartSearch = {
            concurrency = 2;
          };
          thumbnailGeneration = {
            concurrency = 1;
          };
          videoConversion = {
            concurrency = 1;
          };
          workflow = {
            concurrency = 5;
          };
        };
        library = {
          scan = {
            cronExpression = "0 0 * * *";
            enabled = true;
          };
          watch = {
            enabled = false;
          };
        };
        logging = {
          enabled = true;
          level = "log";
        };
        machineLearning = {
          availabilityChecks = {
            enabled = true;
            interval = 30000;
            timeout = 2000;
          };
          clip = {
            enabled = true;
            modelName = "ViT-B-32__openai";
          };
          duplicateDetection = {
            enabled = true;
            maxDistance = 0.01;
            ocr = {
              enabled = true;
              maxResolution = 736;
              minDetectionScore = 0.5;
              minRecognitionScore = 0.8;
              modelName = "PP-OCRv5_mobile";
            };
            urls = [
              "http://localhost:3003"
            ];
          };
          map = {
            darkStyle = "https://tiles.immich.cloud/v1/style/dark.json";
            enabled = true;
            lightStyle = "https://tiles.immich.cloud/v1/style/light.json";
          };
          metadata = {
            faces = {
              import = false;
            };
          };
          newVersionCheck = {
            enabled = true;
          };
          nightlyTasks = {
            clusterNewFaces = true;
            databaseCleanup = true;
            generateMemories = true;
            missingThumbnails = true;
            startTime = "00:00";
            syncQuotaUsage = true;
          };
          notifications = {
            smtp = {
              enabled = false;
              from = "";
              replyTo = "";
              transport = {
                host = "";
                ignoreCert = false;
                password = "";
                port = 587;
                secure = false;
                username = "";
              };
            };
          };
          oauth = {
            # skip the login page and automatically start the OAuth login process
            autoLaunch = false;
            # automatically register a user the first time they sign in
            autoRegister = true;
            buttonText = "Login with Pocket ID";
            clientId = "48b2fd91-1a53-4c24-b3d6-e7d53f19955f";
            # load this value from the secrets immich.env file
            # clientSecret = "";
            # for user without storage quota claim (empty for unlimited quota)
            defaultStorageQuota = null;
            enabled = true;
            # Self-discovery URL for client
            issuerUrl = "https://id.mettavi.cloud/.well-known/openid-configuration";
            # alternative mobile redirect URI
            mobileOverrideEnabled = false;
            mobileRedirectUri = "";
            # algorithm to sign the userinfo response
            profileSigningAlgorithm = "none";
            # user's role
            roleClaim = "immich_role";
            scope = "openid email profile";
            # algorithm used to sign the id token
            signingAlgorithm = "RS256";
            storageLabelClaim = "preferred_username";
            # GiB: -1 for unlimited, 0 to block uploads, any positive value for a fixed quota
            storageQuotaClaim = "immich_quota";
            # wait for HTTP requests
            timeout = 30000;
            tokenEndpointAuthMethod = "client_secret_post";
          };
          passwordLogin = {
            enabled = true;
          };
          reverseGeocoding = {
            enabled = true;
          };
          server = {
            externalDomain = "";
            loginPageMessage = "";
            publicUsers = true;
          };
          storageTemplate = {
            enabled = false;
            hashVerificationEnabled = true;
            template = "{{y}}/{{y}}-{{MM}}-{{dd}}/{{filename}}";
          };
          templates = {
            email = {
              albumInviteTemplate = "";
              albumUpdateTemplate = "";
              welcomeTemplate = "";
            };
          };
          theme = {
            customCss = "";
          };
          trash = {
            days = 30;
            enabled = true;
          };
          user = {
            deleteDelay = 7;
          };
        };
      };
    };

    sops.secrets = {
      "users/${username}/immich/oauthClientSecret.key" = immichSecrets;
      "users/${username}/immich/smtpTransportPassword.key" = immichSecrets;
    };

    users.users.immich.extraGroups = [
      "video"
      "render"
    ];
  };
}
