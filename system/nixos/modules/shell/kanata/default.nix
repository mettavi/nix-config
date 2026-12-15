{
  config,
  lib,
  ...
}:
with lib;
let
  cfg = config.mettavi.system.shell.kanata;
in
{
  options.mettavi.system.shell.kanata = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Install kanata, a tool to improve keyboard usability with advanced customization, on NixOS";
    };
  };

  config = mkIf cfg.enable {
    # NB: The module automatically configures the required permissions for kanata
    # (see https://github.com/jtroo/kanata/blob/main/docs/setup-linux.md)
    # BUT: There seems to be a race condition when starting kanata again after it is disabled
    # see https://github.com/NixOS/nixpkgs/issues/317282 for details
    # This means it is necessary to set hardware.uinput.enable (and possibly users.users.${username}.extraGroups = [ "input" "uinput" ];)
    # first (in the host config) and rebuilding before re-enabling kanata
    # A reboot may also be necessary.

    services.kanata = {
      enable = true;
      keyboards = {
        "home-keys" = {
          # An empty list, the default value, lets kanata detect which input devices are keyboards and intercept them all.
          # Setting this option is necessary to automatically assign different configs to different hosts/devices
          # NOTE: This option is not working on host oona under nixos (even as root with a minimal config - requires more testing)
          # The workaround is to use "linux-dev-names-include" in option extraDefCfg instead

          # devices = [
          # Replace the paths below with the appropriate device paths for your setup.
          # Use `ls /dev/input/by-path/` to find your keyboard devices.
          #   "/dev/input/by-path/pci-0000:e6:00.1-usb-0:5:1.1-event-kbd"
          #   "/dev/input/by-path/pci-0000:e6:00.1-usbv2-0:5:1.1-event-kbd"
          # Prefer `ls /dev/input/by-id/` if possible as this is more stable
          # ASUS G24 GA403WR laptop keyboard (currently not working)
          # "/dev/input/by-id/usb-ITE_Tech._Inc._ITE_Device_8910_-hidraw"
          # "/dev/hidraw0"
          # ];
          config = # lsp
            ''
              ;; see https://github.com/jtroo/kanata/blob/main/parser/src/keys/mod.rs for a list of keys
              (defsrc
               esc
               q w e r t y u i o p
               caps a s d f g h j k l scln
               z x c v b n m , . /
              )

              (defvar
               tap-time 150
               hold-time 200
              )

              (defalias
               nav (layer-while-held navigation)
               ipa (layer-switch ipa)
               base (layer-switch base)
               ;; caps-word by default works on a-z/A-Z and -/_ keys
               ;; spc and other keys will terminate the caps-lock, so typing a sentence will require the key to be reused
               ;; cw (caps-word 5000)
               ;; tap caps-lock again to disable it
               cwt (caps-word-toggle 2000)
               ;; tap for escape, hold for @nav layer
               escnav (tap-hold 100 100 esc @nav)
               ;; trigger a tap when rolling within the timeout (unless second key is released first)
               ;; don't trigger hold for keys from same side ("bilateral combinations")
               ;; Left-hand Home Row Mods ('s' set to rmet for right-hand Pali keys)
               a (tap-hold-except-keys $tap-time $hold-time a lalt (q w e r t a s d f g z x c v b))
               s (tap-hold-except-keys $tap-time $hold-time s rmet (q w e r t a s d f g z x c v b))
               d (tap-hold-except-keys $tap-time $hold-time d lsft (q w e r t a s d f g z x c v b))
               f (tap-hold-except-keys $tap-time $hold-time f lctl (q w e r t a s d f g z x c v b))
               j (tap-hold-except-keys $tap-time $hold-time j rctl (y u i o p h j k l scln n m , . /))
               k (tap-hold-except-keys $tap-time $hold-time k rsft (y u i o p h j k l scln n m , . /))
               l (tap-hold-except-keys $tap-time $hold-time l rmet (y u i o p h j k l scln n m , . /))
               ;; Renamed ';' to 'semi' to avoid Lisp comment parsing errors
               ;; Semicolon home-row mod (uses 'scln' key name to avoid comment syntax errors)
               semi (tap-hold-except-keys $tap-time $hold-time ; ralt (y u i o p h j k l scln n m , . /))

               ;; Sinhala & Pali IPA symbols
               schwa (unicode ə)   ;; e -> ə
               ash   (unicode æ)   ;; a -> æ
               len   (unicode ː)   ;; scln -> ː (length mark) 
               ret-t (unicode ʈ)   ;; t -> ʈ
               ret-d (unicode ɖ)   ;; d -> ɖ
               ret-n (unicode ɳ)   ;; n -> ɳ
               ret-l (unicode ɭ)   ;; l -> ɭ
               pal-n (unicode ɲ)   ;; y -> ɲ
               scr-g (unicode ɡ)   ;; f -> U+0261 IPA script g
               vel-n (unicode ŋ)   ;; g -> ŋ
               lab-v (unicode ʋ)   ;; v -> ʋ
               esh   (unicode ʃ)   ;; s -> ʃ
               ezh   (unicode ʒ)   ;; z -> U+0292 voiced postalveolar fricative (for d + c + z -> d͡ʒ)
               pren  (unicode ⁿ)   ;; b -> ⁿ (for Sinhala prenasalised stops: ⁿd, ⁿɡ)
               prem  (unicode ᵐ)   ;; m -> ᵐ (for ᵐb)
               openo (unicode ɔ)   ;; o -> ɔ
               opene (unicode ɛ)   ;; r -> ɛ
               glott (unicode ʔ)   ;; q -> ʔ
               tie   (unicode ͡)   ;; c -> U+0361 combining tie bar (type between two symbols, e.g. t + c + s -> t͡ʃ)
               strs  (unicode ˈ)   ;; x -> U+02C8 primary stress mark (type before the stressed syllable)
              )

              (deflayer base
               @cwt
               _ _ _ _ _ _ _ _ _ _
               @escnav @a @s @d @f _ _ @j @k @l @semi
               _ _ _ _ _ _ _ _ _ _
              )

              ;; enter this layer with ESC (held-down) + g/h/j/k/l
              (deflayer navigation
               @cwt
               _ _ _ _ _ _ _ _ _ _
               _ _ _ _ _ @ipa left down up rght _
               _ _ _ _ _ _ _ _ _ _ 
              )

              ;; enter this layer with ESC (held down) + g (@escnav + @ipa)
              ;; exit this layer with ESC or CAPS 
              (deflayer ipa
               @base
               @glott @ret-d @schwa @opene @ret-t @pal-n _ _ @openo _
               @base @ash @esh d @scr-g @vel-n _ _ _ @ret-l @len
               @ezh @strs @tie @lab-v @pren @ret-n @prem _ _ _
              )
            '';
          extraDefCfg = ''
            process-unmapped-keys yes
          '';
        };
      };
    };

    # THIS IS A MANUAL SYSTEMD CONFIGURATION FOR TESTING
    # systemd.services.kanata-Asus-G14 = {
    #   enable = false;
    #   unitConfig = {
    #     Description = "Kanata keyboard remapper";
    #     Documentation = "https://github.com/jtroo/kanata";
    #     Wants = "modprobe@uinput.service";
    #     After = "modprobe@uinput.service";
    #   };
    #   serviceConfig = {
    #     Type = "simple";
    #     # User = "kanata";
    #     Environment = [ "PATH=/run/current-system/sw/bin:/etc/profiles/per-user/${username}/bin" ];
    #     ExecStart = "${pkgs.kanata}/bin/kanata --quiet --cfg ${
    #       config.users.users.${username}.home
    #     }/${nix_repo}/system/nixos/modules/shell/kanata/kanata.lsp";
    #     Restart = "no";
    #
    #     # REMOVE ALL HARDENING OPTIONS TO TEST WITH A MINIMAL CONFIG
    #     # Security
    #     # CapabilityBoundingSet = "";
    #     # DeviceAllow = [
    #     #   "/dev/uinput rw"
    #     #   "char-input"
    #     #   "/dev/stdin"
    #     #   "/dev/input/by-id/usb-ITE_Tech._Inc._ITE_Device_8910_-hidraw r"
    #     #   "/dev/hidraw0 r"
    #     # ];
    #     # DevicePolicy = "strict";
    #     # PrivateDevices = true;
    #     # BindPaths = [ "/dev/uinput" ];
    #     # BindReadOnlyPaths = [
    #     #   "/dev/stdin"
    #     #   "/dev/input/"
    #     #   "${config.users.users.${username}.home}/${nix_repo}/"
    #     # ];
    #     # InaccessiblePaths = "/dev/shm";
    #     # LockPersonality = true;
    #     # NoNewPrivileges = true;
    #     # PrivateTmp = true;
    #     # PrivateNetwork = true;
    #     # PrivateUsers = true;
    #     # The following (ProtectClock) can not be enabled, otherwise Kanata can not open /dev/uinput.
    #     # More hardening would require to explicitly list allowed system calls.
    #     #ProtectClock=true
    #     # ProtectHome = true;
    #     # ProtectHostname = true;
    #     # ProtectKernelTunables = true;
    #     # ProtectKernelModules = true;
    #     # ProtectKernelLogs = true;
    #     # ProtectSystem = "strict";
    #     # ProtectControlGroups = true;
    #     # Allow only on AddressFamily and then deny it to effectively deny everything
    #     # RestrictAddressFamilies = [
    #     #   "AF_AX25"
    #     #   "~AF_AX25"
    #     # ];
    #     # RestrictNamespaces = true;
    #     # RuntimeDirectory = "Asus-G14";
    #     # SystemCallArchitectures = "native";
    #     # SystemCallErrorNumber = "EPERM";
    #     # SystemCallFilter = [
    #     #   "@system-service"
    #     #   "~@privileged"
    #     #   "~@resources"
    #     # ];
    #     # RemoveIPC = true;
    #     # IPAddressDeny = "any";
    #     # RestrictSUIDSGID = true;
    #     # RestrictRealtime = true;
    #     # MemoryDenyWriteExecute = true;
    #     # UMask = "0077";
    #   };
    #   wantedBy = [ "multi-user.target" ];
    # };
  };
}
