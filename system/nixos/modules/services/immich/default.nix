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
        backup = {
          beta = false;
          database = {
            cronExpression = "0 02 * * *";
            enabled = false;
            keepLastAmount = 14;
          };
        };
        ffmpeg = {
          accel = "vaapi";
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
          bframes = -1;
          cqMode = "auto";
          crf = 23;
          gopSize = 0;
          maxBitrate = "0";
          preferredHwDevice = "auto";
          preset = "fast";
          realtime = {
            enabled = false;
            resolutions = [
              480
              720
              1080
            ];
            videoCodecs = [
              "h264"
              "hevc"
            ];
          };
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
        integrityChecks = {
          checksumFiles = {
            cronExpression = "0 03 * * *";
            enabled = true;
            percentageLimit = 1;
            timeLimit = 3600000;
          };
          missingFiles = {
            cronExpression = "0 03 * * *";
            enabled = true;
          };
          untrackedFiles = {
            cronExpression = "0 03 * * *";
            enabled = true;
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
          integrityCheck = {
            concurrency = 1;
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
          };
          enabled = true;
          facialRecognition = {
            enabled = true;
            maxDistance = 0.5;
            minFaces = 3;
            minScore = 0.7;
            modelName = "buffalo_l";
          };
          ocr = {
            enabled = true;
            maxResolution = 736;
            minDetectionScore = 0.5;
            minRecognitionScore = 0.8;
            modelName = "PP-OCRv6_medium";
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
          channel = "stable";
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
            enabled = true;
            from = "no-reply@mettavi.cloud";
            replyTo = "";
            transport = {
              host = "9wmsrvh2zzw2.jd2m.mail-manager-smtp.amazonaws.com";
              ignoreCert = false;
              password._secret = config.sops.secrets."users/${username}/immich/smtpTransportPassword.key".path;
              port = 587;
              secure = false;
              username = "inp-5pz2au7azoi3g5rsdza3gjzh";
            };
          };
        };
        oauth = {
          accountManagementUrl = "";
          allowInsecureRequests = false;
          autoLaunch = true;
          autoRegister = true;
          buttonText = "Login with Pocket ID";
          clientId = "48b2fd91-1a53-4c24-b3d6-e7d53f19955f";
          clientSecret._secret = config.sops.secrets."users/${username}/immich/oauthClientSecret.key".path;
          defaultStorageQuota = null;
          enabled = true;
          endSessionEndpoint = "";
          issuerUrl = "https://id.mettavi.cloud/.well-known/openid-configuration";
          mobileOverrideEnabled = false;
          mobileRedirectUri = "";
          profileSigningAlgorithm = "none";
          prompt = "";
          roleClaim = "immich_role";
          scope = "openid email profile";
          signingAlgorithm = "RS256";
          storageLabelClaim = "preferred_username";
          storageQuotaClaim = "immich_quota";
          timeout = 30000;
          tokenEndpointAuthMethod = "client_secret_post";
        };
        passkey = {
          additionalDomains = [

          ];
          domain = null;
          enabled = false;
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
