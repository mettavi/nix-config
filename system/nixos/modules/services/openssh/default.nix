{
  config,
  hostname,
  lib,
  ...
}:
with lib;
let
  cfg = config.mettavi.system.services.openssh;
in
{
  options.mettavi.system.services.openssh = {
    enable = mkOption {
      type = types.bool;
      default = true;
      description = "Enable the ssh server on the system";
    };
    allowRootLogin = mkOption {
      type = types.bool;
      default = false;
      description = "Temporarily allow key-based root login during initial bootstrap";
    };
  };

  config = mkIf cfg.enable {
    services.openssh = {
      enable = true;
      # create a host key if one doesn't exist
      hostKeys = [
        {
          comment = "root@${hostname}";
          path = "/etc/ssh/ssh_${hostname}_ed25519_key";
          rounds = 100;
          type = "ed25519";
        }
      ];
      openFirewall = true; # default = true
      settings = {
        KbdInteractiveAuthentication = false;
        # forbid the use of ssh password authentication
        PasswordAuthentication = false;
        PermitRootLogin = mkDefault (if cfg.allowRootLogin then "prohibit-password" else "no");
      };
    };
  };
}
