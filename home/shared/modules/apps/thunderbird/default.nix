# Code adapted with thanks from:
# https://github.com/khaneliman/khanelinix/blob/0bff25ee02bc35540093118bff7106b460b9aad8/modules/home/programs/graphical/apps/thunderbird/default.nix
{
  config,
  inputs,
  lib,
  nix_repo,
  pkgs,
  secrets_path,
  ...
}:
with lib;
let
  inherit (lib) mkIf;
  inherit (config.lib.file) mkOutOfStoreSymlink;
  cfg = config.mettavi.apps.thunderbird;
  username = config.home.username;
  emailSecrets.sopsFile = "${secrets_path}/secrets/apps/email.yaml";
  # Quick utility functions used inside the modules
  getEmailPrefix = emailStr: builtins.head (lib.splitString "@" emailStr);
in
{
  imports = [ ./birdtray.nix ];

  options.mettavi.apps.thunderbird = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Install and configure the email client thunderbird";
    };
    enableBirdtray = mkOption {
      type = types.bool;
      default = cfg.enable;
      description = "Install and setup the birdtray notifications addon for thunderbird";
    };
    accountsOrder = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Custom ordering of accounts.";
    };
    extraCalendarAccounts = lib.mkOption {
      type =
        let
          accountType = lib.types.submodule {
            options = {
              url = mkOption {
                type = lib.types.str;
                default = null;
                description = "Calendar url";
              };
              readOnly = mkOption {
                type = lib.types.bool;
                default = false;
                description = "Mark calendar as read-only";
              };
              type = mkOption {
                type = (
                  lib.types.enum [
                    "caldav"
                    "http"
                  ]
                );
                default = null;
                description = "Calendar flavor";
              };
            };
          };
        in
        lib.types.attrsOf accountType;
      default = {
        "Australian Holidays" = {
          # or use the public ical address?
          url = "https://calendar.google.com/calendar/ical/en.australian%23holiday%40group.v.calendar.google.com/public/basic.ics";
          readOnly = true;
          type = "http";
        };
        "Uposatha Moondays" = {
          # or use the public ical address?
          url = "http://splendidmoons.github.io/ical/mahanikaya.ical";
          readOnly = true;
          type = "http";
        };
      };
      description = "Extra calendar accounts to configure.";
    };
    extraContactsAccounts = lib.mkOption {
      type =
        let
          accountType = lib.types.submodule {
            options = {
              url = mkOption {
                type = lib.types.str;
                default = null;
                description = "Contacts url";
              };
              type = mkOption {
                type = (
                  lib.types.enum [
                    "carddav"
                    "http"
                    "google_contacts"
                  ]
                );
                default = null;
                description = "Contacts flavor";
              };
            };
          };
        in
        lib.types.attrsOf accountType;
      default = { };
      description = "Extra contacts accounts to configure.";
    };
    extraEmailAccounts = lib.mkOption {
      type =
        let
          accountType = lib.types.submodule {
            options = {
              enable = mkOption {
                type = lib.types.bool;
                default = true;
                description = "Enable this account";
              };
              accountFilters = mkOption {
                type = lib.types.listOf lib.types.str;
                default = builtins.attrNames cfg.filters;
                description = "Filters to use for a specific account";
              };
              address = mkOption {
                type = lib.types.str;
                default = null;
                description = "Email address";
              };
              aliases = mkOption {
                type = lib.types.listOf lib.types.str;
                default = [ ];
                description = "Send-as aliases for this account";
              };
              flavor = mkOption {
                type = (
                  lib.types.enum [
                    "plain"
                    "gmail.com"
                    "runbox.com"
                    "fastmail.com"
                    "mailbox.org"
                    "yandex.com"
                    "outlook.office365.com"
                    "davmail"
                  ]
                );
                default = "gmail.com";
                description = "Email flavor";
              };
              realName = mkOption {
                type = lib.types.str;
                default = inputs.secrets.name;
                description = "Personal name of the account";
              };
            };
          };
        in
        lib.types.attrsOf accountType;
      default = { };
      description = "Extra email accounts to configure.";
    };
    filters = lib.mkOption {
      type =
        let
          filterType = lib.types.submodule {
            options = {
              enabled = mkOption {
                type = types.bool;
                default = true;
                description = "Whether this filter is currently active.";
              };
              name = mkOption {
                type = types.str;
                default = null;
                description = "Descriptive filter name";
              };
              type = mkOption {
                type = types.str;
                default = null;
                description = "Numeric code for filter type";
              };
              action = mkOption {
                type = types.str;
                default = null;
                description = "Action to perform on matched messages.";
              };
              actionValue = mkOption {
                type = types.str;
                default = null;
                description = "Argument passed to the filter action, e.g. a folder path.";
              };
              condition = mkOption {
                type = types.str;
                default = null;
                description = "Condition to match messages against.";
              };
            };
          };
        in
        lib.types.attrsOf filterType;
      default = {
        tagGH = {
          enabled = true;
          name = "Tag Github Emails";
          type = "81";
          action = "AddTag";
          actionValue = "Github";
          condition = "AND (all addresses,contains,github)";
        };
        tagPers = {
          enabled = true;
          name = "Tag Personal Emails";
          type = "81";
          action = "AddTag";
          actionValue = "Personal";
          condition = "OR (all addresses,contains,jhiller@ccn-law.com) OR (all addresses,contains,samovepros@live.com) OR (all addresses,contains,avidgolfer@me.com) OR (all addresses,contains,sunnydays352@yahoo.com)";
        };
      };
      description = "List of message filters to add to this Thunderbird account configuration.";
    };
  };

  config = mkIf cfg.enable {
    catppuccin = mkIf config.catppuccin.enable {
      thunderbird = {
        enable = true;
        flavor = "mocha";
        accent = "mauve";
      };
    };

    programs.thunderbird = {
      enable = true;
      languagePacks = [
        "en-US"
        "en-AU"
      ];
      # settings applied to ALL profiles (optional)
      settings = {
      };
      # see https://thunderbird.github.io/policy-templates
      /*
        Status can be "default", "locked", "user" or "clear"
        "default": Read/Write: Settings appear as default even if factory default differs.
        "locked": Read-Only: Settings appear as default even if factory default differs.
        "user": Read/Write: Settings appear as changed if it differs from factory default.
        "clear": Read/Write: Value has no effect. Resets to factory defaults on each startup.
      */
      policies = {
        DisableFirefoxStudies = true; # this is set in Phoenix
        DisablePocket = true;
        DisableProfileImport = true;
        DisableTelemetry = true; # this is set in Phoenix
        DontCheckDefaultBrowser = true;
        NoDefaultBookmarks = true; # this is set in Pheonix
        # disable first run and update wizards
        OverrideFirstRunPage = "";
        OverridePostUpdatePage = ""; # this is set in Phoenix
        # Preferences."browser.startup.page" = {
        # Open previous windows and tabs
        #   Status = "default";
        #   Value = "3";
        # };
        # override value from Phoenix?
        Preferences."browser.tabs.warnOnClose" = {
          Status = "locked";
          Value = "1";
        };
        # this is set in Phoenix
        # Preferences."widget.use-xdg-desktop-portal.file-picker" = {
        #   Status = "locked";
        #   Value = "1";
        # };
        PromptForDownloadLocation = true;
        SearchBar = "unified";
        TranslateEnabled = true;
      };
      # profiles are saved to ~/.thunderbird on nixos and not to XDG_CONFIG_HOME by default,
      # and there is currently no easy setting to change it
      # See https://github.com/nix-community/home-manager/pull/8456
      profiles = {
        "${username}" =
          let
            inherit (pkgs.nur.repos.rycee.firefox-addons) buildFirefoxXpiAddon;

            allow_html_temp = buildFirefoxXpiAddon rec {
              pname = "allow-html-tmp";
              version = "10.2.1";
              addonId = "{532269cf-a10e-4396-8613-b5d9a9a516d4}";
              url = "https://addons.thunderbird.net/user-media/addons/_attachments/1556/allow_html_temp-${version}-tb.xpi";
              sha256 = "sha256-L/rxwgTpxS2i8BQrvfaTKLMxWUTvP+5g78MY0yQ4bUg=";
              meta = with lib; {
                homepage = "https://www.thunderbird-mail.de/lexicon/entry/226-allow-html-temp-add-on-to-allow-html-only-temporarily";
                description = "Allows to have HTML temporarily enabled (and displayed) in the currently selected message by only one click.";
                license = licenses.mpl20;
                mozPermissions = [
                  "accountsRead"
                  "messagesRead"
                  "activeTab"
                  "storage"
                ];
                platforms = platforms.all;
              };
            };

          in
          {
            isDefault = true;
            inherit (cfg) accountsOrder;
            # search available addons at https://nur.nix-community.org/repos/rycee/
            # see https://github.com/nix-community/home-manager/pull/6033 for instructions on using
            # the buildFirefoxXpiAddon function to install addons not available there
            extensions = with pkgs.nur.repos.rycee.thunderbird-addons; [ allow_html_temp ];
            # Extra preferences to add to file user.js.
            extraConfig = ''
              // always query the calendar live rather than relying on a local 
              // cache comparison that can go stale (see Mozilla bug 1694709)
              // trade-off: no offline access to that calendar
              user_pref("calendar.registry.calendar_${builtins.hashString "sha256" inputs.secrets.email.personal}.cache.enabled", false);
            '';
            # RSS or Atom feeds
            # feedAccounts = {
            #   ${username} = { };
            # };
            # search = {
            #   force = true;
            #   default = "ddg";
            #   privateDefault = "google";
            #   engines =
            #     let
            #       nixSnowflakeIcon = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg";
            #     in
            #     {
            #       "Nix Packages" = {
            #         urls = [
            #           {
            #             template = "https://search.nixos.org/packages";
            #             params = [
            #               {
            #                 name = "type";
            #                 value = "packages";
            #               }
            #               {
            #                 name = "channel";
            #                 value = "unstable";
            #               }
            #               {
            #                 name = "query";
            #                 value = "{searchTerms}";
            #               }
            #             ];
            #           }
            #         ];
            #         icon = nixSnowflakeIcon;
            #         definedAliases = [ "@nixp" ];
            #       };
            #       "Nix Options" = {
            #         urls = [
            #           {
            #             template = "https://search.nixos.org/options";
            #             params = [
            #               {
            #                 name = "channel";
            #                 value = "unstable";
            #               }
            #               {
            #                 name = "query";
            #                 value = "{searchTerms}";
            #               }
            #             ];
            #           }
            #         ];
            #         icon = nixSnowflakeIcon;
            #         definedAliases = [ "@nixo" ];
            #       };
            #       "Home Manager Options" = {
            #         urls = [
            #           {
            #             template = "https://home-manager-options.extranix.com/";
            #             params = [
            #               {
            #                 name = "query";
            #                 value = "{searchTerms}";
            #               }
            #               {
            #                 name = "release";
            #                 value = "master"; # unstable
            #               }
            #             ];
            #           }
            #         ];
            #         icon = nixSnowflakeIcon;
            #         definedAliases = [ "@hmo" ];
            #       };
            #     };
            # };
            settings = {
              "extensions.autoDisableScopes" = 0; # automatically enable extensions
              # "browser.display.use_system_colors" = true;
              # "browser.theme.dark-toolbar-theme" = true;
              # "calendar.timezone.useSystemTimezone" = true;
              # "datareporting.healthreport.uploadEnabled" = false;
              # "font.name.sans-serif.x-western" = "Rubik";
              # "font.size.variable.x-western" = 17;
              # "gfx.webrender.all" = true;
              # "gfx.webrender.enabled" = true;
              # "intl.regional_prefs.use_os_locales" = true; # Date and Time Formatting: Regional settings locale
              # "layers.acceleration.force-enabled" = true;
              # "mail.accounthub.enabled" = false; # OVERRIDE?
              # "mail.biff.play_sound" = false;
              # "mail.compose.big_attachments.notify" = false;
              # "mail.compose.default_to_paragraph" = false;
              # "mail.compose.double_line_spacing" = false;
              # compact imap mail folders regularly without asking first
              # see https://support.mozilla.org/en-US/kb/compacting-folders
              "mail.purge.ask" = false;
              # "mail.shell.checkDefaultClient" = false; # already set in dove
              # "mail.spam.manualMark" = true;
              # "mail.tabs.drawInTitlebar" = true; # already set in dove
              "mailnews.default_sort_order" = 2; # descending, 1 for ascending
              # 17 = None
              # 18 = Date
              # 19 = Subject
              # 20 = Author
              # 21 = ID (Order Received)
              # 22 = Thread
              # 23 = Priority
              # 24 = Status
              # 25 = Size
              # 26 = Flagged
              # 27 = Unread
              # 28 = Recipient
              # 29 = Location
              # 30 = Label
              # 31 = Junk Status
              # 32 = Attachments
              # 33 = Account
              # 34 = Custom
              # 35 = Received
              # "mailnews.default_sort_type" = 18;
              # "mailnews.message_display.disable_remote_image" = false; # OVERRIDE?
              # "mailnews.start_page.enabled" = false; # already set in dove
              # Add a new tag to be used in the message filter
              "mailnews.tags.github.color" = "#BB40BF";
              "mailnews.tags.github.tag" = "Github";
              # https://superuser.com/a/13551
              # "mailnews.wraplength" = 80;
              # "messenger.startup.action" = 0;
              # "network.cookie.cookieBehavior" = 1;

              ###### TRR settings ######
              # this is the best setting when using a flaky mobile hotspot connection
              "network.trr.mode" = 5; # DoH off, use system DNS (simplest, most robust)
              # "network.trr.mode" = 2;   # try DoH first for encrypted lookups, fall back to system DNS if it fails
              # NOTE: Avoid going back to mode 3, since that one makes a mail client stop working entirely
              # whenever the DoH server can't be reached.

              # override the dove settings; do not prompt before going online on launch
              # 0 = remember previous, 1 = ask, 2 = online, 3 = offline
              "offline.startup_state" = 2;
              # "pdfjs.enabledCache.state" = true;
              # "privacy.donottrackheader.enabled" = true;
              # "privacy.fingerprintingProtection" = true;
              # "privacy.firstparty.isolate" = true;
              # "privacy.purge_trackers.date_in_cookie_database" = "0";
              # "privacy.resistFingerprinting" = true;
              # "privacy.trackingprotection.emailtracking.enabled" = true;
              # "privacy.trackingprotection.enabled" = true;
              # "privacy.trackingprotection.fingerprinting.enabled" = true;
              # "privacy.trackingprotection.socialtracking.enabled" = true;
              # "svg.context-properties.content.enabled" = true;
              # "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
              # "toolkit.telemetry.enabled" = false;
            };
          };
      };
    };

    accounts = {
      calendar.accounts =
        let
          mkCalendarConfig =
            {
              url,
              readOnly,
              type,
            }:
            {
              remote = {
                inherit type url;
                userName = inputs.secrets.email.personal;
              };
              thunderbird = {
                inherit readOnly;
                enable = true;
                profiles = [
                  username
                ];
              };
            };
        in
        {
          # To add new google calendars, go to the calendar's "settings and sharing" page and grab the
          # calendar ID. Then interpolate: "https://apidata.googleusercontent.com/caldav/v2/${calendar_id}/events/"
          # NB: The trailing slash is required
          "${inputs.secrets.email.personal}" = {
            remote = {
              type = "caldav";
              url = "https://apidata.googleusercontent.com/caldav/v2/${inputs.secrets.email.personal}/events/";
              userName = inputs.secrets.email.personal;
            };
            primary = true;
            thunderbird = {
              enable = true;
              profiles = [
                username
              ];
            };
          };
        }
        // lib.mapAttrs (_name: mkCalendarConfig) cfg.extraCalendarAccounts;

      contact.accounts =
        let
          mkContactsConfig =
            {
              url,
              type,
            }:
            {
              remote = {
                inherit type url;
                userName = inputs.secrets.email.personal;
              };
              thunderbird = {
                enable = true;
                profiles = [
                  username
                ];
              };
            };
        in
        {
          "${inputs.secrets.email.personal}" = {
            remote = {
              type = "carddav";
              url = "https://www.googleapis.com/carddav/v1/principals/${inputs.secrets.email.personal}/lists/default/";
              userName = inputs.secrets.email.personal;
            };
            thunderbird = {
              # the contacts for the primary email account are already added
              enable = false;
              profiles = [
                username
              ];
            };
          };
        }
        // lib.mapAttrs (_name: mkContactsConfig) cfg.extraContactsAccounts;

      email.accounts =
        let
          mkEmailConfig =
            {
              enable ? true,
              address,
              accountFilters ? builtins.attrNames cfg.filters,
              aliases ? [ ],
              flavor ? "gmail.com",
              primary ? false,
              realName ? inputs.secrets.name,
            }:
            let
              finalEnable =
                if flavor == "davmail" && !config.mettavi.services.davmail.enable then
                  lib.warn "Davmail account '${address}' is disabled because davmail service is not enabled." false
                else
                  enable;

            in
            {
              enable = finalEnable;
              inherit
                address
                aliases
                flavor
                primary
                realName
                ;
              passwordCommand = "cat ${config.sops.secrets."users/email/${username}/${address}".path}";
              signature = {
                delimiter = ''
                  ~*~*~*~*~*~*~*~*~*~*~*~
                '';
                showSignature = "append";
                text = ''
                  ${realName}
                  ${address}
                '';
              };
              userName = lib.mkIf (flavor == "davmail") address;
              thunderbird = {
                enable = finalEnable;
                profiles = [
                  username
                ];
                perIdentitySettings = id: { };
                settings =
                  id:
                  let
                    escAddress = replaceStrings [ "@" ] [ "%40" ] address;
                    # 1. Define your base/generic settings
                    baseSettings = {
                      # disable the "friendly" directory names with the ${folderName} variable (unreliable)
                      # "mail.server.server_${id}.directory" =
                      #   "/home/${username}/.thunderbird/${username}/ImapMail/${folderName}";
                      # "mail.server.server_${id}.directory-rel" = "[ProfD]ImapMail/${folderName}";

                      "mail.server.server_${id}.autosync_max_age_days" = 30;

                      "mail.identity.id_${id}.reply_on_top" = 1;
                      "mail.identity.id_${id}.sig_bottom" = false;
                      "mail.identity.id_${id}.sig_on_fwd" = true;
                      "mail.identity.id_${id}.htmlSigFormat" = false;

                    };

                    # 2. Define conditional Gmail overrides
                    gmailSettings = lib.optionalAttrs (flavor == "gmail.com") {
                      # Disables Thunderbird's local "Sent" copy tool
                      # This lets Gmail's server natively handle the sent indexing without duplicates
                      "mail.identity.id_${id}.fcc" = false;
                      # Gmail treats deletion differently based on model preferences
                      # Value 0 tells Thunderbird to simply mark it deleted locally (stripping Inbox label)
                      "mail.server.server_${id}.delete_model" = 0;
                      "mail.server.server_${id}.spamLevel" = 0;
                      # FORCE GLOBAL DEFAULT FALLBACKS TO FALSE
                      # "mail.server.default.autosync_offline_stores" = false;
                      # "mail.server.default.offline_download" = false;
                      # Now safely unchecked globally per account
                      # "mail.server.server_${id}.autosync_offline_stores" = false;
                      # "mail.server.server_${id}.offline_download" = false;

                      # Disable standard Thunderbird archiving for this identity
                      "mail.identity.id_${id}.archive_enabled" = false;

                      # Force immediate background label synchronization on deletion
                      "mail.server.server_${id}.download_on_biff" = true;
                      "mail.server.server_${id}.expunge_after_delete" = true;

                      # Clean-up duplicate management rules for this specific account
                      "mail.server.server_${id}.show_only_subscribed_folders" = true;
                      "mail.server.server_${id}.using_subscription" = true;
                      "mail.server.server_${id}.check_all_folders_for_new" = false;
                      "mail.server.server_${id}.biff_minus_download" = true;

                      # UK ENGLISH LOCALIZATION OVERRIDE:
                      # This forces Thunderbird to map its trash functions to Gmail's "Bin" folder
                      "mail.server.server_${id}.trash_folder_name" = "[Gmail]/Bin";

                      # Force Drafts to save straight into Gmail's server-side Drafts folder
                      "mail.identity.id_${id}.draft_folder" = "imap://${escAddress}@imap.gmail.com/[Gmail]/Drafts";
                      "mail.identity.id_${id}.drafts_folder_picker_mode" = "0";
                    };
                  in
                  # 3. Perform a safe deep merge instead of a list concatenation or shallow replacement
                  lib.recursiveUpdate baseSettings gmailSettings;
              };
            };
        in
        {
          "${inputs.secrets.email.personal}" = mkEmailConfig {
            address = inputs.secrets.email.personal;
            aliases = [ inputs.secrets.email.monk ];
            primary = true;
          };
        }
        // lib.mapAttrs (_name: mkEmailConfig) cfg.extraEmailAccounts;
    };

    # Write mutable, writable filter files during Home Manager generation switches
    home.activation =
      let
        allAccounts = config.accounts.email.accounts;

        # Script generator that writes an ordinary writable file for each account
        generateFilterCommands =
          name: value:
          let
            folderName = getEmailPrefix value.address;

            accountFilters =
              if value.address == inputs.secrets.email.personal then
                builtins.attrNames cfg.filters
              else
                (cfg.extraEmailAccounts.${value.address}.accountFilters or (builtins.attrNames cfg.filters));

            filterNames = lib.filterAttrs (n: v: builtins.elem n accountFilters) cfg.filters;

            # 1. FIXED: Build a clean, raw text block that perfectly matches legacy Thunderbird syntax
            filterTextContent = ''
              version="9"
              logging="no"
            ''
            + lib.concatStringsSep "\n" (
              lib.concatMap (f: [
                "name=\"${f.name}\""
                "enabled=\"${if f.enabled then "yes" else "no"}\""
                "type=\"${f.type}\""
                "action=\"${f.action}\""
                "actionValue=\"${f.actionValue}\""
                "condition=\"${f.condition}\""
              ]) (builtins.attrValues filterNames)
            )
            + "\n";

            # Pass the raw string payload directly to writeText
            filterContentFile = pkgs.writeText "msgFilterRules.dat" filterTextContent;

            # disable the friendly ${folderName} config
            # targetDir = "$HOME/.thunderbird/${username}/ImapMail/${folderName}";
          in
          lib.optionalString value.enable ''
            PROFILE_IMAP="$HOME/.thunderbird/${username}/ImapMail"
            if [ -d "$PROFILE_IMAP" ]; then
            # Find the active directory mapping on disk by matching files or directories
            # If a folderName fragment or directory matching hash exists, inject rules into it
              for target in "$PROFILE_IMAP"/*"${folderName}"* "$PROFILE_IMAP"/????????????????????????????????????????????????????????????????; do
                if [ -d "$target" ]; then
                  echo "Injecting filter rules safely into active directory: $target"
                  cp -f "${filterContentFile}" "$target/msgFilterRules.dat"
                  chmod 600 "$target/msgFilterRules.dat"
                fi
              done
            fi
          '';
      in
      {
        # Injects the script securely into Home Manager's standard generation process
        setupThunderbirdFilters = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          echo "Declaratively setting up writable Thunderbird filters..."
          ${lib.concatStringsSep "\n" (lib.mapAttrsToList generateFilterCommands allAccounts)}
        '';
      };

    # link without copying to nix store (manage externally) - must use absolute paths
    home.file.".thunderbird/${username}/persdict.dat" = {
      source = mkOutOfStoreSymlink "${config.home.homeDirectory}/${nix_repo}/home/shared/modules/apps/thunderbird/persdict.dat";
    };

    # define sops secrets for these main email accounts on all hosts
    # other accounts are specified in the host config
    sops.secrets = {
      "users/${username}/email/${inputs.secrets.email.monk}" = emailSecrets;
      "users/${username}/email/${inputs.secrets.email.personal}" = emailSecrets;
    };

    # https://github.com/gyunaev/birdtray/issues/426
    # This fixes birdtray not being able to see if thunderbird is running, because birdtray doesn't
    #  have good wayland support.
    xdg.desktopEntries.thunderbird = {
      name = "Thunderbird";
      actions = {
        "profile-manager-window" = {
          exec = "env GDK_BACKEND=x11 thunderbird -ProfileManager";
          name = "Profile Manager";
        };
      };
      categories = [
        "Network"
        "Chat"
        "Email"
        "Feed"
        "GTK"
        "News"
      ];
      comment = "Read and write e-mails or RSS feeds, or manage tasks on calendars.";
      exec = "env GDK_BACKEND=x11 thunderbird --name thunderbird %U";
      genericName = "Email Client";
      icon = "thunderbird";
      mimeType = [
        "message/rfc822"
        "x-scheme-handler/mailto"
        "text/calendar"
        "text/x-vcard"
      ];
      settings = {
        Keywords = "mail;email;e-mail;messages;rss;calendar;address book;addressbook;chat";
        StartupWMClass = "thunderbird";
      };
      startupNotify = true;
    };

    xdg.mimeApps = {
      enable = true;
      defaultApplications = {
        "x-scheme-handler/mailto" = "thunderbird.desktop";
      };
    };
  };
}
