{
  description = "Metta's Nix system flake";

  inputs = {
    ####################### MAIN INPUTS ##########################

    ######### NIXOS #########
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-26_11.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-26_05.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-25_11.url = "github:NixOS/nixpkgs/nixos-25.11";
    # Do not override cachyos-kernel nixpkgs input, otherwise there can
    # be mismatch between patches and kernel version
    cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    # fan daemon for T2 macs (for host lady on MBP)
    t2fanrd.url = "github:GnomedDev/T2FanRD";
    # Manages Podman containers and networks on NixOS via Quadlet
    quadlet-nix.url = "github:SEIAROTg/quadlet-nix";

    ####### HOME_MANAGER #########
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager-26_11 = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs-26_11";
    };
    home-manager-26_05 = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs-26_05";
    };
    home-manager-25_11 = {
      url = "github:nix-community/home-manager/release-25.11";
      inputs.nixpkgs.follows = "nixpkgs-25_11";
    };
    home-manager-darwin = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    ######## NIX-ON-DROID ########

    nix-on-droid = {
      url = "github:nix-community/nix-on-droid";
      inputs.nixpkgs.follows = "nixpkgs-25_11";
      inputs.home-manager.follows = "home-manager-25_11";
    };

    ######## NIX-DARWIN ########
    nixpkgs-darwin.url = "github:NixOS/nixpkgs/nixpkgs-unstable"; # for nix-darwin
    # migrate to this input when 26.05 stable is released, which is the last version to support intel darwin
    # nixpkgs-26_05.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    nix-darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };
    # HOMEBREW
    nix-homebrew = {
      url = "github:zhaofengli/nix-homebrew";
      # inputs.nixpkgs.follows = "nixpkgs-darwin";
    };
    # if mutableTaps is disabled in homebrew.nix, these taps must be declared here AND in homebrew.nix
    # NB: do not use the brew "shorthand" which excludes the "homebrew-" part of the GH url
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
    # Removed due to bug with sbcl dependency on intel darwin, see https://github.com/hraban/mac-app-util/issues/20
    # mac-app-util = {
    #   url = "github:hraban/mac-app-util";
    #   inputs.nixpkgs.follows = "nixpkgs-darwin";
    # };

    ####################### PERSONAL REPOS #######################
    secrets = {
      # use this address with ssh keys after initial setup
      url = "git+ssh://git@github.com/mettavi/nix-secrets.git?ref=main&shallow=1";
      # use this address with a GH personal access token (PAT) for initial install
      # NB: add the PAT directly to the nix.conf file with "access-tokens = github.com=<PAT>" (do not use nix.settings)
      # url = "github:mettavi/nix-secrets";
      inputs = { };
    };

    ################# OTHER APPS (alphabetical) ##################
    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dove = {
      url = "git+https://gitlab.com/celenityy/Dove.git?ref=pages";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.phoenix.follows = "phoenix";
    };
    firefox-gnome-theme = {
      url = "github:rafaelmardojai/firefox-gnome-theme";
      flake = false;
    };
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      # essential library functions from the nixpkgs collection
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    jellarr = {
      url = "github:venkyr77/jellarr/faeb5c70999592cb7763e68a93924503df0ada9e";
    };
    nixCats = {
      url = "github:BirdeeHub/nixCats-nvim";
    };
    nix-vscode-extensions = {
      url = "github:nix-community/nix-vscode-extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # use a ready-made database for nix-index/nix-locate rather than building it locally
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    obsidian-extensions = {
      url = "github:karaolidis/nix-obsidian-extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    phoenix = {
      url = "git+https://gitlab.com/celenityy/Phoenix.git?ref=pages";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nixos = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix-darwin = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };
    tmux-which-key = {
      url = "github:mettavi/tmux-which-key/d02a3280352d27164354355e78ad20284de46b07";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    wrappers = {
      url = "github:BirdeeHub/nix-wrapper-modules";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    ################# NEOVIM PLUGINS (alphabetical) ##################
    plugins-json5 = {
      url = "github:json5/json5";
      flake = false;
    };
    plugins-jsonlint = {
      url = "github:zaach/jsonlint";
      flake = false;
    };
    # These 2 are already in nixpkgs, however this ensures you always fetch the most up to date version!
    plugins-lze = {
      url = "github:BirdeeHub/lze";
      flake = false;
    };
    plugins-lzextras = {
      url = "github:BirdeeHub/lzextras";
      flake = false;
    };
    plugins-vim-maximizer = {
      url = "github:szw/vim-maximizer";
      flake = false;
    };

    # INSTALL A PINNED VERSION OF A NIX PACKAGE WITH:
    # METHOD 1 (flake.nix): specific_package.url = "github:nixos/nixpkgs/commit_hash_from_nixhub.io";
    # Then add the following to environment.systemPackages or an overlay:
    # inputs.specific_package.legacyPackages.${pkgs.stdenv.hostPlatform.system}.package_name_from_nixhub.io
    # METHOD 2 (flake.lock - simpler for short-term fixes, eg. when the bug fix is already committed):
    # run 'nix flake lock --override-input nixpkgs github:NixOS/nixpkgs/<commit hash>', or
    # 'sudo nixos-rebuild switch --override-input nixpkgs github:NixOS/nixpkgs/<commit hash>'
    # (This is more reliable than editing flake.lock manually)

  };

  outputs =
    inputs@{ self, flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {

      # To import an internal flake module: ./other.nix
      # To import an external flake module:
      #   1. Add foo to inputs
      #   2. Add foo as a parameter to the outputs function
      #   3. Add here: foo.flakeModule
      imports = [
        ./hosts.nix
      ];

      systems = [
        "x86_64-linux"
        "x86_64-darwin"
      ];

      perSystem =
        {
          config,
          self',
          inputs',
          pkgs,
          system,
          ...
        }:
        {
          # Per-system attributes can be defined here. The self' and inputs'
          # module parameters provide easy access to attributes of the same
          # system.

          # Equivalent to  inputs'.nixpkgs.legacyPackages.hello;
          # packages.default = pkgs.hello;
          packages.bootstrap-host = pkgs.callPackage ./home/shared/bin/bootstrap-host.nix { };
        };

      flake = {
        # The usual flake attributes can be defined here, including system-
        # agnostic ones like nixosModule and system-enumerating ones, although
        # those are more easily expressed in perSystem.
        nix_repo = ".nix-config";
        secrets_path = toString inputs.secrets;
      };
    };
}
