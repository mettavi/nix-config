{
  config,
  secrets_path,
  ...
}:
let
  username = config._module.args.sops_username or config.home.username;
in
{
  imports = [
    ./sops-templates
  ];

  sops = {
    defaultSopsFile = "${secrets_path}/secrets/common.yaml"; # must have no password!
    age.keyFile = "${config.xdg.configHome}/sops/age/keys.txt";
    # It's also possible to use a ssh key, but only when it has no password:
    #age.sshKeyPaths = [ "/home/user/path-to-ssh-key" ];

    secrets = {
      "users/${username}/cachix_auth_token" = {
      };
      "users/${username}/github_token" = {
      };
      "users/${username}/nixAccessTokens" = { };
    };
    # secrets.test = {
    #   # sopsFile = ./secrets.yml.enc; # optionally define per-secret files
    #
    #   # %r gets replaced with a runtime directory, use %% to specify a '%'
    #   # sign. Runtime dir is $XDG_RUNTIME_DIR on linux and $(getconf
    #   # DARWIN_USER_TEMP_DIR) on darwin.
    #   path = "%r/test.txt";
    # };
  };
}
