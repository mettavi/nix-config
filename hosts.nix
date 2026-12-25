{
  inputs,
  lib,
  self,
  ...
}:
let
  adminKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILLefqc5FD0nZQLMUF6xfUTSZItumpd7AWPe0MP2JzoI timotheos@oona"
  ];
  # -------------------------------------------------------------
  # 1. DATA MATRICES: Centralized configurations list
  # -------------------------------------------------------------
  nixosHosts = {
    oona = {
      system = "x86_64-linux";
      channel = "nixpkgs";
      profile = "physical";
    };
    lady = {
      system = "x86_64-linux";
      channel = "nixpkgs";
      profile = "physical";
    };
    blue = {
      system = "x86_64-linux";
      channel = "nixpkgs-26_11";
      profile = "physical";
    };
    remus = {
      system = "x86_64-linux";
      channel = "nixpkgs-26_11";
      profile = "physical";
    };
    ################################# NIXOS QEMU TEST VMs #############################################
    # Builds a pre-baked NixOS VM that mounts your host's /nix/store read-only
    # via 9p/virtiofs — great for testing NixOS services, but it has no real root disk for disko + nixos-anywhere to partition
    # run "nix build -L .#nixosConfigurations.nix-guest.config.system.build.vm" to create the guest vm
    # launch the vm with "QEMU_KERNEL_PARAMS=console=ttyS0 ./result/bin/run-nixos-vm -nographic; reset"
    # For ssh connections, add QEMU_NET_OPTS="hostfwd=tcp:127.0.0.1:2222-:22"...
    # to set up port fowarding to the guest and add the "-p 2222" flag to ssh.
    # See https://nix.dev/tutorials/nixos/nixos-configuration-on-vm and
    # https://dev.to/vst/running-nixos-guests-on-qemu-3lpa

    # 🌟 Fully-Equipped VM (Inherits common.nix, home-manager, users, etc.)
    nix-guest-full = {
      system = "x86_64-linux";
      channel = "nixpkgs-26_11";
      profile = "equipped-vm";
    };
    # 🌟 Barebones Experimental VMs (Completely clean, no global overrides)
    nix-guest = {
      system = "x86_64-linux";
      channel = "nixpkgs-26_11";
      profile = "barebones-vm";
    };
    # test-vm2   = { system = "x86_64-linux"; channel = "nixpkgs"; profile = "barebones-vm"; }; # Easy to add more!
  };

  darwinHosts = {
    mack = {
      system = "x86_64-darwin";
    };
  };

  androidHosts = {
    coco = {
      system = "aarch64-linux";
      channel = "nixpkgs-25_11";
    };
  };

  ################################  NIXOS-ANYWHERE BUILDS  ######################################
  # nix run github:nix-community/nixos-anywhere -- --generate-hardware-config nixos-generate-config ./hardware-configuration.nix \
  # --flake <path to configuration>#<configuration name> -i <identity_file> --build-on remote \
  # --print-build-log --target-host username@<ip address>
  initHosts = {
    # Nixos-anywhere bootstrap environment targets
    # remus-init = {
    #   system = "x86_64-linux";
    #   channel = "nixpkgs-26_05";
    #   targetHost = "remus";
    #   username = "timotheos";
    # };
  };

  # -------------------------------------------------------------
  # 2. SHARED INJECTORS: Reusable variables block
  # -------------------------------------------------------------
  sharedArgs = hostname: {
    inherit
      hostname
      inputs
      self
      ;
    inherit (self) nix_repo secrets_path;
  };

in
{

  options.flake.nixOnDroidConfigurations = lib.mkOption {
    type = lib.types.attrsOf lib.types.raw;
    default = { };
    description = "Nix-on-Droid configurations exposed as flake outputs.";
  };

  config = {
    # -------------------------------------------------------------
    # 3. GENERATION GENERATORS: Mapping layouts to flake-parts
    # -------------------------------------------------------------

    # --- Standard NixOS Configs ---
    # Build nixos flake using: sudo nixos-rebuild switch --flake .#hostname
    # NB: do not pass the deprecated 'system' alias to 'lib.nixosSystem',
    # set 'nixpkgs.hostPlatform.system' here and use it or 'stdenv.hostPlatform.system' in nix code instead
    flake.nixosConfigurations =
      (builtins.mapAttrs (
        hostname: hostAttrs:
        let
          hostNixpkgs = inputs."${hostAttrs.channel}";
        in
        hostNixpkgs.lib.nixosSystem {
          specialArgs = sharedArgs hostname;
          modules = [
            ./hosts/${hostname}/configuration.nix
            {
              nixpkgs.hostPlatform = hostAttrs.system;
            }
          ]
          # If the host is physical, it gets the hardware scan
          ++ (lib.optional (hostAttrs.profile == "physical") ./hosts/${hostname}/hardware-configuration.nix)
          # If the host is NOT a barebones VM, it inherits your whole global setup
          ++ (lib.optionals (hostAttrs.profile != "barebones-vm") [
            ./system/nixos/common.nix
            inputs."home-manager${
              if hostAttrs.channel == "nixpkgs" then "" else "-26_11"
            }".nixosModules.home-manager
          ]);
        }
      ) nixosHosts)

      # --- 🌟 Bootstrapping NixOS Profiles ---
      # nix run github:nix-community/nixos-anywhere -- --generate-hardware-config nixos-generate-config ./hardware-configuration.nix \
      # --flake <path to configuration>#<configuration name> -i <identity_file> --build-on remote \
      # --print-build-log --target-host username@<ip address>
      // (builtins.mapAttrs (
        initName: initAttrs:
        inputs."${initAttrs.channel}".lib.nixosSystem {
          specialArgs = {
            hostname = initAttrs.targetHost;
            inherit inputs self;
            inherit (initAttrs) username;
          };
          modules = [
            inputs.disko.nixosModules.disko
            ./hosts/${initAttrs.targetHost}/configuration.nix
            {
              networking.hostName = initAttrs.targetHost;
              nixpkgs.hostPlatform = initAttrs.system;
              nixpkgs.config.allowUnfree = true;
              # The Git revision of the top-level flake from which this configuration was built
              system.configurationRevision = self.rev or self.dirtyRev or null;
              users.users.root.openssh.authorizedKeys.keys = adminKeys;

              users.users.${initAttrs.username} = {
                isNormalUser = true;
                home = "/home/${initAttrs.username}";
                # allow the admin user to configure networking and use sudo
                extraGroups = [
                  "networkmanager"
                  "wheel"
                ];
                openssh.authorizedKeys.keys = adminKeys;
              };

              nix.settings.experimental-features = [
                "nix-command"
                "flakes"
              ];
              programs.git.enable = true;
              programs.vim.enable = true;
              services.openssh = {
                # Enable the OpenSSH daemon
                enable = true;
                # create a host key
                hostKeys = [
                  {
                    comment = "root@${initAttrs.targetHost}";
                    path = "/etc/ssh/ssh_${initAttrs.targetHost}_ed25519_key";
                    rounds = 100;
                    type = "ed25519";
                  }
                ];
                settings.PermitRootLogin = "prohibit-password";
              };
            }
          ];
        }
      ) initHosts);

    # --- 🌟 Darwin Profiles ---
    # Build darwin flake using: sudo darwin-rebuild switch --flake .#hostname
    flake.darwinConfigurations = builtins.mapAttrs (
      hostname: hostAttrs:
      inputs.nix-darwin.lib.darwinSystem {
        specialArgs = sharedArgs hostname;
        modules = [
          ./hosts/${hostname}/configuration.nix
          {
            networking.hostName = hostname;
            nixpkgs.hostPlatform = hostAttrs.system;
            nixpkgs.config.allowUnfree = true;
            nix.settings.experimental-features = [
              "nix-command"
              "flakes"
            ];
            nix.extraOptions = "warn-dirty = false";
          }
          ./system/darwin/activation.nix
          ./system/darwin/brew.nix
          ./system/darwin/generic.nix
          ./system/darwin/macos.nix
          ./system/darwin/packages.nix
          ./system/darwin/services.nix
          ./system/darwin/nix-homebrew.nix
          ./system/darwin/modules
          ./system/shared
          ./system/shared/modules

          # this provides a wrapper for the nix-index package (no need to install separately)
          inputs.nix-index-database.darwinModules.nix-index
          inputs.sops-nix-darwin.darwinModules.sops
          inputs.home-manager-darwin.darwinModules.home-manager
          {
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = "nix-backup";
              overwriteBackup = true;
              extraSpecialArgs = sharedArgs hostname;
              sharedModules = [ inputs.sops-nix-darwin.homeManagerModules.sops ];
            };
          }
        ];
      }
    ) darwinHosts;

    # --- 🌟 Nix-on-Droid Profiles ---
    # Build using: nix-on-droid switch --flake .#hostname
    flake.nixOnDroidConfigurations = builtins.mapAttrs (
      hostname: hostAttrs:
      let
        hostNixpkgs = inputs."${hostAttrs.channel}";
      in
      inputs.nix-on-droid.lib.nixOnDroidConfiguration {
        pkgs = import hostNixpkgs {
          inherit (hostAttrs) system;
          config.allowUnfree = true;
          overlays = [
            inputs.nix-on-droid.overlays.default
          ];
        };
        extraSpecialArgs = sharedArgs hostname;
        modules = [
          ./hosts/${hostname}/configuration.nix
          {
            nix.extraOptions = ''
              experimental-features = nix-command flakes
              warn-dirty = false
            '';
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = "nix-backup";
              extraSpecialArgs = sharedArgs hostname;
              sharedModules = [ inputs.sops-nixos.homeManagerModules.sops ];

              # Equivalent to home-manager.users.<user> on NixOS/Darwin:
              config = ./hosts/${hostname}/home.nix;
            };
          }
        ];
      }
    ) androidHosts;
  };
}
