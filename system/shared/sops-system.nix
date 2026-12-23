{
  config,
  hostname,
  lib,
  pkgs,
  secrets_path,
  username,
  ...
}:
{
  sops = {
    defaultSopsFile = "${secrets_path}/secrets/common.yaml";
    # If you use something different from YAML, you can also specify it here:
    #sops.defaultSopsFormat = "yaml";
    age = {
      keyFile = "/var/lib/sops-nix/key.txt";
      # do not generate the age key from an SSH key
      sshKeyPaths = [ ];
      generateKey = false;
    };
    gnupg.sshKeyPaths = [ ];
    # secrets will be output to /run/secrets
    # secrets required for user creation are handled in respective ./users/<username>.nix files
    # because they will be output to /run/secrets-for-users and only when the user is assigned to a host.
    secrets = lib.mkMerge [
      {
        # For home-manager a separate age key is used to decrypt secrets and must be placed onto the host. This is because
        # the user doesn't have read permission for the host ssh private key. However, we can bootstrap the age key from
        # the secrets decrypted by the age key.
        "users/${username}/encryption_key_home" = {
          owner = "${config.users.users.${username}.name}";
          # We need to ensure the entire directory structure is that of the user...
          path = "${config.users.users.${username}.home}/.config/sops/age/keys.txt";
        };
        # wifi passwords to configure wireless networks
        "users/${username}/wifi.env" = {
          owner = "${username}";
        };
      }
      # nixos hashed user passwords
      (lib.mkIf pkgs.stdenv.hostPlatform.isLinux (
        lib.mapAttrs' (
          _: usrCfg:
          lib.nameValuePair "users/${usrCfg.username}/${usrCfg.username}-${hostname}-hashpw" {
            neededForUsers = true;
            sopsFile = "${secrets_path}/secrets/hosts/${hostname}.yaml";
          }
        ) (lib.filterAttrs (_: u: u.enable && u.hasPassword) config.mettavi.system.userConfig)
      ))
    ];
  };
  # The containing folders are created as root and if this is the first ~/.config/ entry,
  # the ownership is busted and home-manager can't target because it can't write into .config...
  # See: https://github.com/Mic92/sops-nix/issues/381
  system.activationScripts.sopsSetAgeKeyOwnership =
    let
      ageFolder = "${config.users.users.${username}.home}/.config/sops/age";
      user = config.users.users.${username}.name;
      group = if pkgs.stdenv.hostPlatform.isDarwin then "staff" else "users";
    in
    ''
      mkdir -p ${ageFolder} || true
      chown -R ${user}:${group} "${config.users.users.${username}.home}/.config";
    '';
}
