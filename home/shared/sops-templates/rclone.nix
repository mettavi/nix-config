{
  config,
  secrets_path,
  ...
}:
let
  rcloneSecrets.sopsFile = "${secrets_path}/secrets/apps/rclone.yaml";
  username = config._module.args.sops_username or config.home.username;
in
{
  sops = {
    secrets = {
      # SSH KEYS
      # "users/${username}/${username}-${hostname}_ed25519" = {
      #   path = "${config.home.homeDirectory}/.ssh/${username}-${hostname}_ed25519";
      #   mode = "0600";
      #   sopsFile = "${secrets_path}/secrets/hosts/${hostname}.yaml";
      # };
      # "users/${username}/${username}-${hostname}_ed25519.pub" = {
      #   path = "${config.home.homeDirectory}/.ssh/${username}-${hostname}_ed25519.pub";
      #   # ssh-agent on nixos would refuse to connect without changing the permissions from 0400
      #   mode = "0644";
      #   sopsFile = "${secrets_path}/secrets/hosts/${hostname}.yaml";
      # };
      # RCLONE KEYS
      # rclone auth token for onedrive service
      "users/${username}/rclone_keys/rclone_1d_token" = rcloneSecrets;
      # rclone application key for backblaze b2 service
      "users/${username}/rclone_keys/rclone_b2_appkey" = rcloneSecrets;
      # rclone access key id for AWS S3 Glacier Deep Archive bucket
      "users/${username}/rclone_keys/rclone_aws_gda_keyid" = rcloneSecrets;
      # rclone access key secret for AWS S3 Glacier Deep Archive bucket
      "users/${username}/rclone_keys/rclone_aws_gda_keysecret" = rcloneSecrets;
      # rclone obfuscated encryption password
      "users/${username}/rclone_keys/rclone_aws_gda_crypt" = rcloneSecrets;
    };
    templates = {
      # rclone config file with secrets
      # only "backend flags" can be added to the rclone.conf
      "rclone.conf" = {
        content = # bash
          ''
            [onedrive]
            type = onedrive
            token = ${config.sops.placeholder."users/${username}/rclone_keys/rclone_1d_token"}
            drive_id = 0F811515C935D85C
            drive_type = personal
            # Permanently delete files on remote removal
            hard_delete = true
            # improves performance, except when used from the root (root/directory in onedrive:root/directory)
            delta = true

            [b2]
            type = b2
            account = 004471da6ad00020000000001
            key = ${config.sops.placeholder."users/${username}/rclone_keys/rclone_b2_appkey"}
            # Permanently delete files on remote removal
            hard_delete = true

            [aws_gda]
            type = s3
            provider = AWS
            access_key_id = ${config.sops.placeholder."users/${username}/rclone_keys/rclone_aws_gda_keyid"}
            secret_access_key = ${
              config.sops.placeholder."users/${username}/rclone_keys/rclone_aws_gda_keysecret"
            }
            region = us-east-1
            acl = private
            storage_class = DEEP_ARCHIVE

            [aws_gda-crypt]
            type = crypt
            remote = aws_gda:mettavi-archive-useast1
            # rclone obfuscated encryption password
            password = ${config.sops.placeholder."users/${username}/rclone_keys/rclone_aws_gda_crypt"}
            directory_name_encryption = false
          '';
        path = "${config.xdg.configHome}/rclone/rclone.conf";
      };
    };
  };
}
