{
  config,
  hostname,
  inputs,
  lib,
  modulesPath,
  pkgs,
  username,
  ...
}:
{
  imports = [
    # imports for initial install with nixos-anywhere and disko
    # subsequently the disko config will configure fstab
    # NB: hardware-configuration.nix is auto-generated during install and is imported in the hosts.nix function
    (modulesPath + "/installer/scan/not-detected.nix")
    (modulesPath + "/profiles/qemu-guest.nix")
    ./disko-config.nix
  ];

  # install the ghostty terminfo (which is missing from current versions of terminfo) for ssh sessions to this host
  # environment.systemPackages = with pkgs; [ ghostty.terminfo ];

  ########## IMPORTANT SETTINGS ###########

  # SETUP INITIAL ACCESS
  # set up root access to prevent initial password problems for the primary user
  users.users.root = {
    # hashedPassword = "$y$j9T$kD6Saa3hxt3U5YCkHGtBp/$ybiLXiDq1f6EitKgQTPB8Nyw2BzvI2QOI0IlR.TKyf1";
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILLefqc5FD0nZQLMUF6xfUTSZItumpd7AWPe0MP2JzoI timotheos@oona"
    ];
  };

  users.users.${username} = {
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILLefqc5FD0nZQLMUF6xfUTSZItumpd7AWPe0MP2JzoI timotheos@oona"
    ];
  };

  ########## SYSTEM ARCHITECTURE ###########

  # enable in-memory compressed devices and swap space
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    priority = 100;
  };

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.wiki/wiki/FAQ/When_do_I_update_stateVersion).
  system.stateVersion = "26.05";

  # SYSTEM MODULES SETTINGS
  mettavi = {
    system = {
      apps = {
        bitwarden = {
          enable = true;
          # see the 'services.caddy' code below to prevent networking authentication errors
          backup = true;
          # this address works with the caddy module below
          server.address = "https://vault.localhost:8443";
          # desktop automatically defaults to false on blue
        };
      };
      devices = {
        # create and mount btrfs subvolumes using disko
        disko-btrfs.enable = true;
      };
      profiles = {
        # hostinger vps (eg. ssh hardening)
        vps = {
          enable = true;
          netInterface = "ens18";
          ip4 = {
            addr = "${inputs.secrets.vps.app.ip4.addr}";
            prefix = 24;
            gateway = "${inputs.secrets.vps.app.ip4.gateway}";
          };
          ip6 = {
            addr = "${inputs.secrets.vps.app.ip6.addr}";
            prefix = 48;
            gateway = "${inputs.secrets.vps.app.ip6.gateway}";
          };
        };
      };
      services = {
        apprise.enable = true;
        bookorbit = {
          enable = true;
          appUrl = "https://books.${inputs.secrets.domain.primary}";
        };
        immich.enable = true;
        newt.enable = true;
        ntfy = {
          enable = true;
          onFailureUnits = [
            "bookorbit"
            "immich-server"
            "immich-machine-learning"
            "newt"
            "postgresql"
            "syncthing"
            "vaultwarden"
            "webdav"
            # likely future deployments
            # "grampsweb"
            # "jellyfin"
            # "paperless-personal"
            # "paperless-genealogy"
          ];
        };
        postgresql.enable = true;
        syncthing.enable = true;
        vaultwarden.enable = true;
        webdav = {
          enable = true;
          users = {
            # Automatically expects WEBDAV_FLOCCUS_USER / WEBDAV_FLOCCUS_PASS
            # and isolates files to /var/lib/webdav/bookmarks
            floccus = {
              subDirectory = "bookmarks";
            };
            # Example for adding another app later:
            # Automatically expects WEBDAV_JOPLIN_USER / WEBDAV_JOPLIN_PASS
            # and isolates files to /var/lib/webdav/joplin
            # joplin = { };
          };
        };
        restic = {
          enable = true;
          jobs = {
            "${hostname}" = {
              localConfig = {
                timerConfig = {
                  # Run every day at 3:00 AM
                  OnCalendar = "03:00";
                  Persistent = true;
                  RandomizedDelaySec = "30m";
                };
              };
              repo = "rclone:b2:";
              volumes = {
                "@adminhome" = {
                  exclusions = [
                    ".Trash-0"
                    ".Trash-1000"
                    ".local/share/Trash"
                    ".local/share/containers/.Trash-1000"
                    ".npm"
                  ];
                  mount = "/home/${username}";
                  paths = [ "." ];
                };
                # "@adminmedia" = {
                #   exclusions = [
                #     ".Trash-0"
                #     ".Trash-1000"
                #   ];
                #   mount = "/home/${username}/media";
                #   paths = [ "." ];
                # };
                "@root" = {
                  exclusions = [
                    ".Trash-0"
                    "var/backup/postgresql/*.prev.sql"
                    # these can be regenerated by immich
                    "var/lib/immich/encoded-video"
                    "var/lib/immich/thumbs"
                    # do not backup temporary VMs
                    "var/lib/libvirt/images/test"
                  ];
                  mount = "/";
                  paths = [
                    "etc/group"
                    "etc/machine-id"
                    "etc/NetworkManager/system-connections"
                    "etc/passwd"
                    "etc/ssh/ssh_${hostname}_ed25519_key*"
                    "etc/subgid"
                    "var/backup/postgresql"
                    "var/backup/luks"
                    # includes the important /var/lib/nixos
                    "var/lib"
                  ];
                };
                "@roothome" = {
                  exclusions = [
                    ".Trash-0"
                    ".local/share/Trash"
                  ];
                  mount = "/root";
                  paths = [ "." ];
                };
                "@vlpostgres" = {
                  exclusions = [ ".Trash-0" ];
                  mount = "/var/lib/postgresql";
                  paths = [ "." ];
                };
              };
            };
          };
        };
      };
      # enable system users
      userConfig = {
        timotheos.enable = true;
      };
    };
  };

  services.caddy = {
    enable = true;
    globalConfig = ''
      auto_https disable_redirects
    '';
    virtualHosts."https://vault.localhost:8443".extraConfig = ''
      bind 127.0.0.1
      tls internal
      reverse_proxy 127.0.0.1:8222
    '';
  };

  # ensure the caddy directories are accessible by the admin user (for Bitwarden backup jobs)
  systemd.services.caddy.serviceConfig.ExecStartPost = pkgs.writeShellScript "caddy-export-root-ca" ''
    for i in $(seq 1 30); do
      if [ -f /var/lib/caddy/.local/share/caddy/pki/authorities/local/root.crt ]; then
        chmod 0755 \
          /var/lib/caddy \
          /var/lib/caddy/.local \
          /var/lib/caddy/.local/share \
          /var/lib/caddy/.local/share/caddy \
          /var/lib/caddy/.local/share/caddy/pki \
          /var/lib/caddy/.local/share/caddy/pki/authorities \
          /var/lib/caddy/.local/share/caddy/pki/authorities/local
        chmod 0644 /var/lib/caddy/.local/share/caddy/pki/authorities/local/root.crt
        exit 0
      fi
      sleep 0.5
    done
  '';

  # Allow user services (bitwarden-backup) to read Caddy's local root CA certificate
  # systemd.tmpfiles.rules = [
  #   "z /var/lib/caddy 0755 caddy caddy -"
  #   "z /var/lib/caddy/.local 0755 caddy caddy -"
  #   "z /var/lib/caddy/.local/share 0755 caddy caddy -"
  #   "z /var/lib/caddy/.local/share/caddy 0755 caddy caddy -"
  #   "z /var/lib/caddy/.local/share/caddy/pki 0755 caddy caddy -"
  #   "z /var/lib/caddy/.local/share/caddy/pki/authorities 0755 caddy caddy -"
  #   "z /var/lib/caddy/.local/share/caddy/pki/authorities/local 0755 caddy caddy -"
  #   "z /var/lib/caddy/.local/share/caddy/pki/authorities/local/root.crt 0644 caddy caddy -"
  # ];

  services.syncthing = lib.mkIf config.mettavi.system.services.syncthing.enable {
    openDefaultPorts = true;
    # do not enforce that the Host header looks like localhost
    # (its behind a pangolin/traefik reverse proxy)
    settings.gui.insecureSkipHostcheck = true;
  };

  # (HOST-SPECIFIC) HOME-MANAGER SETTINGS
  home-manager.users.${username} = {
    home = {
      # https://nixos.wiki/wiki/FAQ/When_do_I_update_stateVersion
      stateVersion = "26.05";
    };
  };
}
