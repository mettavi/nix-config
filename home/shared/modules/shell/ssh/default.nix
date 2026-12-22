{
  config,
  hostname,
  inputs,
  lib,
  options,
  ...
}:
with lib;
let
  cfg = config.mettavi.shell.ssh;
  useNewSsh = options.programs.ssh ? settings;
  username = config._module.args.sops_username or config.home.username;
  # Shared SSH host blocks
  sshBlocks = {
    "github.com" = {
      identityFile = "${config.home.homeDirectory}/.ssh/${username}-${hostname}_ed25519";
      # Completely decouple GitHub from multiplexing rules
      controlMaster = "no";
    };
    "*.${inputs.secrets.domain.primary}" = {
      compression = true;
      # Stops slow cellular DNS lookups from stalling connection handshakes
      addressFamily = "inet";
    };
    "*" = {
      forwardAgent = false;
      # add ssh keys to ssh-agent when making the first connection
      # (helpful for caching passphrases and finding non-standard key names)
      # NB: ssh-agent must be started, eg. using NIXOS startAgent option (enabled by default on darwin)
      # NB: this is not required if the keychain utility or the Bitwarden SSH Agent is being used
      addKeysToAgent = "no";
      # Speeds up high-latency setups by compressing text streams
      compression = false;
      # more robust settings for control* options (especially a shorter controlPath value)
      controlMaster = "auto"; # use an existing ssh connection if available
      controlPath = "~/.ssh/master-%C";
      controlPersist = "10m";
      hashKnownHosts = false;
      # Send a background ping every 15 seconds to keep a cellular tunnel open
      serverAliveInterval = 15;
      # Allow up to 4 missed pings (1 minute total) before giving up on a dead socket
      serverAliveCountMax = 4;
      userKnownHostsFile = "~/.ssh/known_hosts";
    }
    // (
      # Let the OS track TCP connections alongside OpenSSH protocols
      if useNewSsh then { tcpKeepAlive = true; } else { extraOptions.TCPKeepAlive = "yes"; }
    );
  };
in
{
  options.mettavi.shell.ssh = {
    enable = mkOption {
      type = types.bool;
      default = true;
      description = "Install and configure ssh";
    };
  };

  config = mkIf cfg.enable {

    # Use programs.ssh.settings on HM >= 26.05
    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;
    }
    // (
      if options.programs.ssh ? settings then
        {
          settings = sshBlocks;
        }
      else
        {
          matchBlocks = sshBlocks;
        }
    );
  };
}
