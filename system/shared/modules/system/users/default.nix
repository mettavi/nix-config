{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
with lib;
let
  platform = if pkgs.stdenv.hostPlatform.isDarwin then "darwin" else "nixos";
  # Get all users defined for your nix systems
  cfg = config.mettavi.system;
in
{
  # make the user module options available
  imports = [
    ./user_opts.nix
  ];

  config = mkMerge [
    {
      # create a database of users for all nix systems
      mettavi.system.userConfig = {
        timotheos = {
          # pull encrypted "soft" secrets from private git rep
          fullname = inputs.secrets.name;
          description = "Mettavihari";
          email = inputs.secrets.email.gitHub;
        };
      };

      # USE THE DECLARED OPTIONS AND USER DATA TO SET UP USERS ON THE SYSTEM

      # create a personal group for the user
      users.groups = mapAttrs (
        name: usrCfg:
        mkIf usrCfg.enable {
          members = [ "${usrCfg.username}" ];
        }
      ) cfg.userConfig;

      # the mapAttrs' (note the apostrophe) function allows to change the name as well as the value
      home-manager.users = mapAttrs' (
        name: usrCfg:
        nameValuePair (usrCfg.username) (
          mkIf usrCfg.enable {
            imports = [
              ../../../../../home/shared/dots.nix
              ../../../../../home/shared/programs.nix
              ../../../../../home/shared/sops-home.nix
              ../../../../../home/shared/modules
              ../../../../../home/${platform}
              # see color demos at https://github.com/catppuccin/catppuccin
              inputs.catppuccin.homeModules.catppuccin
            ];
            home = {
              # username and homeDirectory are set automatically when using home-manager as a system module
              # username = "${usrCfg.username}";
              # homeDirectory =
              #   if pkgs.stdenv.hostPlatform.isDarwin then "/Users/${usrCfg.username}" else "/home/${usrCfg.username}";
              # make programs use XDG directories whenever supported
              preferXdgDirectories = true;
            };
          }
        )
      ) cfg.userConfig;

      # pass the primary admin user's username to other system modules
      _module.args.username = cfg.userConfig.timotheos.username;
      # NB: setting _module.args to a value from config will cause an infinite recursion
      # _module.args.username = config.users.users.timotheos.name;
    }
    # NixOS-only settings
    (mkIf pkgs.stdenv.hostPlatform.isLinux {
      users.users = mapAttrs (
        name: usrCfg:
        mkIf usrCfg.enable {
          description = usrCfg.description;
          extraGroups = usrCfg.extraGroups;
          hashedPasswordFile = usrCfg.passwordHashFile;
          home = "/home/${usrCfg.username}";
          isNormalUser = usrCfg.isNormalUser;
          shell = pkgs.${usrCfg.shell};
          uid = usrCfg.userId;
        }
      ) cfg.userConfig;

      # if the host does not set a user password, allow passwordless sudo
      security.sudo.wheelNeedsPassword =
        let
          wheelUsers = lib.filterAttrs (_: u: u.enable && builtins.elem "wheel" u.extraGroups) cfg.userConfig;
        in
        lib.mkIf (lib.any (u: !u.hasPassword) (lib.attrValues wheelUsers)) false;
    })

    # Darwin-only settings
    (mkIf pkgs.stdenv.hostPlatform.isDarwin {
      users.users = mapAttrs (
        name: usrCfg:
        mkIf usrCfg.enable {
          description = usrCfg.description;
          home = "/Users/${usrCfg.username}";
          shell = pkgs.${usrCfg.shell};
        }
      ) cfg.userConfig;
    })
  ];
}
