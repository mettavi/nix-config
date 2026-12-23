{
  config,
  hostname,
  inputs,
  lib,
  nixosConfig ? { },
  options,
  ...
}:
with lib;
let
  cfg = config.mettavi.shell.ssh;
  defaultKey = "${config.home.homeDirectory}/.ssh/${username}-${hostname}_ed25519${pubSuffix}";
  # Point to .pub when Bitwarden SSH Agent holds the private key; fall back to private key path otherwise
  pubSuffix = optionalString (cfg.publicKey != null) ".pub";
  useBitwardenAgent = nixosConfig.mettavi.system.apps.bitwarden.enable or false;
  useNewSsh = options.programs.ssh ? settings;
  username = config._module.args.sops_username or config.home.username;
  # Shared SSH host blocks
  sshBlocks = {
    "github.com" = {
      identityFile = defaultKey;
      # Completely decouple GitHub from multiplexing rules
      controlMaster = "no";
    };
    "*.${inputs.secrets.domain.primary}" = {
      # Stops slow cellular DNS lookups from stalling connection handshakes
      addressFamily = "inet";
      identityFile = defaultKey;
      compression = true;
      user = username;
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
    // optionalAttrs useBitwardenAgent {
      identityAgent = "~/.bitwarden-ssh-agent.sock";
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
    publicKey = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Public SSH key for this host when using an external SSH agent like Bitwarden";
    };
  };

  config = mkIf cfg.enable {
    # Write the public key declaratively on hosts using Bitwarden SSH Agent
    # so `IdentityFile` can match the key inside the agent without a private key file on disk
    home.file.".ssh/${username}-${hostname}_ed25519.pub" = mkIf (cfg.publicKey != null) {
      text = cfg.publicKey;
      force = true;
    };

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
