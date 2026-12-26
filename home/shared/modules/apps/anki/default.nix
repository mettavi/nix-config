{
  config,
  hostname,
  inputs,
  lib,
  pkgs,
  secrets_path,
  ...
}:
with lib;
let
  cfg = config.mettavi.apps.anki;
  username = config.home.username;
  bundledThemes = "${pkgs.ankiAddons.recolor}/share/anki/addons/recolor/themes";
  recolorThemes = {
    tokyo-night = ./tokyo-night.json;
    catppuccin-mocha = "${bundledThemes}/(dark) Catppuccin Mocha.json";
    nord = "${bundledThemes}/Nord.json";
  };
  posDropdown = pkgs.anki-utils.buildAnkiAddon {
    pname = "pos-dropdown";
    version = "0.1.0";
    src = ./pos-dropdown;
  };
in
{
  options.mettavi.apps.anki = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Install and configure anki";
    };
    theme = mkOption {
      type = types.nullOr (types.enum (attrNames recolorThemes));
      default = null;
      description = "AnkiRecolor theme preset to apply, or null to use Anki's built-in theme";
    };
  };

  config = mkIf cfg.enable {
    sops.secrets = {
      "users/${username}/anki_syncKey" = {
        sopsFile = "${secrets_path}/secrets/hosts/${hostname}.yaml";
      };
    };

    programs.anki = {
      enable = true;
      addons = [
        # Adds more sorting options to the browser
        (pkgs.ankiAddons.advanced-browser.withConfig {
          config = {
            "Table content" = "Selectable";
          };
        })
        posDropdown
      ]
      ++ optional (cfg.theme != null) (
        pkgs.ankiAddons.recolor.withConfig {
          config = builtins.fromJSON (builtins.readFile recolorThemes.${cfg.theme});
        }
      );
      answerKeys = [
        {
          ease = 1; # By default, 1 = Again, 2 = Hard, 3 = Good, and 4 = Easy
          key = "1";
        }
        {
          ease = 2;
          key = "2";
        }
        {
          ease = 3;
          key = "3";
        }
        {
          ease = 4;
          key = "4";
        }
      ];
      hideBottomBar = false;
      hideBottomBarMode = null; # null or one of "fullscreen", "always"
      hideTopBar = false;
      hideTopBarMode = null; # null or one of "fullscreen", "always"
      language = "en_AU"; # display language
      minimalistMode = false; # Minimalist user interface mode
      profiles = {
        "${username}" = {
          default = true;
          sync = {
            autoSync = true;
            autoSyncMediaMinutes = 0; # set to 0 to disable
            keyFile = "${config.sops.secrets."users/${username}/anki_syncKey".path}"; # Path to a file containing the sync account sync key
            networkTimeout = 60; # secs
            syncMedia = true;
            url = null; # custom sync server
            username = inputs.secrets.email.personal;
            usernameFile = null;
          };
        };
      };
      # Disable various animations and transitions of the user interface
      reduceMotion = false;
      spacebarRatesCard = true; # Spacebar (or enter) also answers card.
      style = "native"; # null or one of "anki", "native"
      theme = "dark";
      uiScale = 1.0; # between 1.0 and 2.0
      # NB: selecting "vulkan" caused rendering problems in the GUI
      videoDriver = null; # null or one of "opengl", "angle", "software", "metal", "vulkan", "d3d11"
    };
  };
}
