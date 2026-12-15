{
  config,
  lib,
  pkgs,
  username,
  ...
}:
with lib;
with lib.gvariant;
let
  cfg = config.mettavi.system.devices.sinhala;
in
{
  options.mettavi.system.devices.pali = {
    enable = mkEnableOption "Set up the system to read and write with Sinhala characters";
  };

  config = mkIf cfg.enable {
    fonts.packages = with pkgs; [
      charis-sil
      noto-fonts-sinhala
    ];

    home-manager.users.${username} = mkIf config.mettavi.system.desktops.gnome.enable {
      dconf.settings = {
        "org/gnome/desktop/input-sources" = {
          # enable the custom pps keyboard layout above as an input source in gnome
          sources = [
            (mkTuple [
              "ibus"
              "m17n:si:sayura"
            ])
          ];
        };
      };
    };
  };
}
