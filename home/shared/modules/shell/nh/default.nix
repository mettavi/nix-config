{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) optionals;
  cfg = config.mettavi.shell.nh;
in
{
  options.mettavi.shell.nh = {
    enable = lib.mkEnableOption "Install the nh (nix helper) tool";
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages =
      with pkgs;
      (optionals config.mettavi.system.profiles.vps) [
        # this is required for generating faster diffs on remote rebuilds using the 'nh' tool
        dix # Blazingly fast tool to diff Nix related things
      ];
    programs.nh = {
      enable = true;
    };
    home.sessionVariables = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
      # prevent nh from checking for flakes "experimental features" on darwin (which it can't read from determinate nix.conf)
      NH_NO_CHECKS = "1";
    };
  };
}
