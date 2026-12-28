{
  config,
  inputs,
  lib,
  pkgs,
  username,
  ...
}:
with lib;
let
  cfg = config.mettavi.system.devices.logitech;
in
{
  options.mettavi.system.devices.logitech = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Set up and configure logitech devices";
    };
  };

  config = mkIf cfg.enable {
    hardware.logitech = {
      # enable support for Logitech Wireless Devices
      wireless = {
        enable = true; # installs ltunify and logitech-udev-rules packages
      };
    };

    # Temporary workaround for hid-parser failing to build with flit-core 4.2.0
    # (breaks solaar and logitech-udev-rules).
    # TODO: Remove once https://github.com/NixOS/nixpkgs/issues/607147 (PR #607160) reaches nixos-unstable.
    nixpkgs.overlays = [
      (_final: prev: {
        solaar = prev.solaar.override {
          python3Packages = prev.python3Packages // {
            hid-parser = prev.python3Packages.hid-parser.overridePythonAttrs (old: {
              postPatch = (old.postPatch or "") + ''
                substituteInPlace pyproject.toml \
                  --replace-fail "'flit_core >=3.2,<4'" "'flit_core'"
              '';
            });
          };
        };
      })
    ];

    # 1. Enable Solaar (The open source driver for Logitech devices) and its background service
    programs.solaar = {
      enable = true;
      # Enable the systemd service for each user
      userService = {
        enable = true;
        extraArgs = [ "--restart-on-wake-up" ];
        window = "hide";
      };
    };

    # 2. Tell the system tray daemon to actively listen to Solaar's hardware events
    services.udev.packages = [ pkgs.solaar ];

    home-manager.users.${username} =
      { config, nixosConfig, ... }:
      let
        inherit (config.lib.file) mkOutOfStoreSymlink;
      in
      {
        home.packages =
          with pkgs.gnomeExtensions;
          lib.mkIf (nixosConfig.mettavi.system.desktops.gnome.enable) [
            solaar-extension # Allow Solaar to support certain features on non-X11 systems (eg. rules)
          ];
        dconf.settings = lib.mkIf (nixosConfig.mettavi.system.desktops.gnome.enable) {
          "org/gnome/shell" = {
            disable-user-extensions = false;
            enabled-extensions = [
              "solaar-extension@sidevesh"
            ];
          };
        };
        xdg.configFile = {
          # link without copying to nix store (manage externally) - must use absolute paths
          # mkOutOfStoreSymlink is required to allow the lazy-lock.json file to be writable
          "solaar/config.yaml".source =
            mkOutOfStoreSymlink "${inputs.self}/home/nixos/dots/solaar/config.yaml";
        };
      };
  };
}
