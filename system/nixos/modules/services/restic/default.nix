{
  config,
  hostname,
  lib,
  pkgs,
  secrets_path,
  utils,
  username,
  ...
}:
with lib;
let

  cfg = config.mettavi.system.services.restic;

  # NB: All backup jobs need to use the hostname (eg. see the host's configuration.nix)
  backupHome = "${hostname}-${username}/restic";
  # Filter only the backup jobs where 'enable = true'
  enabledJobs = filterAttrs (name: job: job.enable) cfg.jobs;
  # Filter enabled jobs that backup to a removable disk
  diskJobs = filterAttrs (name: job: job.enable && job.vol_label != "") cfg.jobs;
  notifyEnabled = cfg.desktopNotifications || cfg.ntfy.enable;

  # 1. Define all your custom tools in one place
  scriptDefinitions = {
    "backup-now" = {
      type = "trigger";
      prefix = "restic-backups-";
      description = "Restic backup";
    };
    "sync-b2" = {
      type = "trigger";
      prefix = "rclone-sync-";
      description = "Rclone cloud sync";
    };
    "backup-status" = {
      type = "status";
      prefixes = [
        "restic-backups-"
        "rclone-sync-"
      ];
      description = "Backup & Sync Status";
    };
  };

  # 2. The "Factory" function that builds the scripts
  makeCustomScript =
    name: conf:
    pkgs.writeShellScriptBin name (
      if conf.type == "trigger" then # bash
        ''
          # --- TRIGGER SCRIPT LOGIC ---
          if [ -z "$1" ]; then
            echo "Usage: ${name} <job-name>"
            echo "Available ${conf.description} jobs:"
            ${pkgs.systemd}/bin/systemctl list-unit-files "${conf.prefix}*" --no-legend | \
              ${pkgs.gawk}/bin/awk '{print $1}' | ${pkgs.gnused}/bin/sed 's/${conf.prefix}//g' | ${pkgs.gnused}/bin/sed 's/.service//g'
            exit 1
          fi

          JOB_NAME="${conf.prefix}$1.service"
          echo "🚀 Triggering ${conf.description}: $1..."
          sudo ${pkgs.systemd}/bin/systemctl start "$JOB_NAME"
          echo "✅ Job started. Follow logs with: journalctl -u $JOB_NAME -f"
        ''
      else
        ''
          # --- STATUS SCRIPT LOGIC ---
          echo "--- ${conf.description} ---"
          printf "%-30s %-20s %-10s\n" "UNIT" "LAST EXIT" "RESULT"
          echo "----------------------------------------------------------------------"

          # Iterate through all specified prefixes
          for prefix in ${builtins.concatStringsSep " " conf.prefixes}; do
            for unit in $(${pkgs.systemd}/bin/systemctl list-unit-files "$prefix*" --no-legend | ${pkgs.gawk}/bin/awk '{print $1}'); do
              # Extract the timestamp and the last result (success/failed/etc)
              INFO=$(${pkgs.systemd}/bin/systemctl show "$unit" --property=InactiveExitTimestamp --property=Result --value | ${pkgs.coreutils}/bin/tr '\n' ' ')
              printf "%-30s %-20s\n" "$unit" "$INFO"
            done
          done
        ''
    );

  # Reusable notification helper
  mkNotify =
    {
      title,
      msg,
      urgency ? "normal",
      icon ? "info",
      runAsUser ? null,
      action ? null, # e.g., "view_log=View Log"
      timeout ? null,
    }:
    let
      # Use a bash subshell to generate a timestamp (e.g., 20:45:10)
      timestamp = "$(date +'%H:%M:%S')";

      # Construct optional flags
      actionFlag = if action != null then "--action='${action}'" else "";
      timeoutFlag = if timeout != null then "-t ${toString timeout}" else "";

      # We use double quotes for the title so Bash can expand the $(date) subshell
      notifyCmd = "${pkgs.libnotify}/bin/notify-send ${actionFlag} ${timeoutFlag} --urgency=${urgency} --icon=${icon} --app-name='Restic' \"${title} [${timestamp}]\" '${msg}'";
    in
    if runAsUser == null then
      # Version for services already running as the user (e.g., rclone)
      # bash
      ''
        export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus
        ${notifyCmd}
      ''
    else
      # Version for root services needing to notify a user (e.g., restic)
      # bash
      ''
        # Find the primary user's ID
        USER_ID=$(id -u ${runAsUser})
        # Run notify-send as that user, pointing to their DBus session
        # This allows a system-root process to "talk" to your desktop
        /run/wrappers/bin/sudo -u ${runAsUser} \
          DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$USER_ID/bus \
          XDG_RUNTIME_DIR=/run/user/$USER_ID \
          /bin/sh -c ${lib.escapeShellArg notifyCmd}
      '';

  # 3. Map the definitions into a list of packages
  customScripts = lib.mapAttrsToList (name: conf: makeCustomScript name conf) scriptDefinitions;

  # SHARED SETTINGS FOR EVERY RESTIC CONFIGURATION
  commonConfig = {
    checkOpts = [
      "--with-cache" # just to make checks faster
    ];
    createWrapper = mkDefault true;
    # Extra arguments passed to 'restic backup'
    # No mkDefault here so job.localConfig.extraBackupArgs appends to this list
    extraBackupArgs = [
      "--tag ${hostname}"
    ];
    # Prevent the system from sleeping while backing up
    inhibitsSleep = mkDefault true;
    # create the repo if it doesn't exist
    initialize = mkDefault true;
    # Use a wrapper to pass the parent id to workaround problem with --files-from flag discussed at
    # https://github.com/restic/restic/issues/2246
    package = mkDefault (
      pkgs.writeShellScriptBin "restic"
        # bash
        ''
          # If the command is 'backup', we inject our parent logic
          if [[ "$1" == "backup" ]]; then
            shift # remove 'backup' from the argument list
            
            echo "Custom Wrapper: Determining latest snapshot for host ${hostname}..."
            
            # Extract the ID of the latest snapshot
            # We use --quiet to avoid extra noise in the JSON output
            # Filter by host so we never pick a snapshot from another machine
            PARENT_ID=$(${pkgs.restic}/bin/restic --json snapshots --host "${hostname}" --quiet | \
              ${pkgs.jq}/bin/jq -r 'try max_by(.time) | .short_id // empty')

            if [ -n "$PARENT_ID" ]; then
              echo "Custom Wrapper: Using parent snapshot $PARENT_ID"
              exec ${pkgs.restic}/bin/restic backup --parent "$PARENT_ID" "$@"
            else
              echo "Custom Wrapper: No existing snapshots found for ${hostname}. Starting fresh."
              exec ${pkgs.restic}/bin/restic backup "$@"
            fi
          else
            # For all other commands (unlock, check, etc.), execute normally
            exec ${pkgs.restic}/bin/restic "$@"
          fi
        ''
    );
    # Wrapped in mkDefault so a job can cleanly replace the entire retention policy
    pruneOpts = mkDefault [
      "--keep-daily 7"
      "--keep-weekly 5"
      "--keep-monthly 12"
      "--keep-yearly 10"
      "--group-by tags"
    ];
    rcloneConfigFile =
      mkDefault
        config.home-manager.users.${username}.sops.templates."rclone.conf".path;
    # Individual keys use mkDefault so job.localConfig.rcloneOptions can override
    # specific settings while inheriting all other defaults
    rcloneOptions = lib.mapAttrs (_: lib.mkDefault) {
      # checkers do the equality checking of files during a sync
      checkers = "50";
      # The number of file transfers to run in parallel
      transfers = "50";
      # Use recursive listing if available; uses more memory but fewer transactions
      fast-list = true;
      # Log to stderr (captured automatically by systemd journald)
      log-level = "INFO";
      # max files queued at once for being checked or transferred
      max-backlog = "30000";
      # allocate x% of threads to the smallest items (hence 100-x% to largest)
      order-by = "size,mixed,75";
      # NB: the --progress flag is intended for interactive use
      # (emitting ANSI cursor-movement escape codes), not a systemd service
      retries = "3"; # default 3
      stats = "2m";
      # -v, --verbose count (-v or 1 INFO, -vv or 2 DEBUG)
      # NB: Overridden by the log-level option
      # verbose = 1; # default is NOTICE
    };
    runCheck = mkDefault false;
    # run backups when the removable disk is mounted, not on a schedule
    # Default to manual/udev trigger; override in job.localConfig for scheduled VPS backups
    timerConfig = mkDefault null;
  };

  # Filter only the backup jobs where 'enable = true'
  enabledJobs = filterAttrs (name: job: job.enable) cfg.jobs;

  # Filter jobs that backup to a removable disk
  diskJobs = filterAttrs (name: job: job.enable && job.vol_label != "") cfg.jobs;

in
{
  options.mettavi.system.services.restic = {
    enable = mkOption {
      type = types.bool;
      default = false;
      description = "Set up and configure restic backup jobs";
    };
    desktopNotifications = mkOption {
      type = types.bool;
      default = config.mettavi.system.desktops.gnome.enable or false;
      description = "Whether to send desktop notifications using zenity or notify-send (disable on VPS hosts)";
    };
    jobs = mkOption {
      type =
        with lib.types;
        # NB: the job attribute name must be the hostname (set in the host's configuration.nix)
        attrsOf (submodule {
          options = {
            enable = mkOption {
              type = bool;
              default = true;
              description = "Whether to enable this backup job";
            };
            checkParts = mkOption {
              type = int;
              default = 7;
              description = "Number of subsets to divide the restic repo into for rotating checks (e.g. 7 for weekly, 365 for yearly)";
            };
            localConfig = mkOption {
              type = attrs;
              default = { };
              description = "Local job config options that override the defaults";
            };
            repo = mkOption {
              type = str;
              description = "The restic repository to backup to";
            };
            user = mkOption {
              type = str;
              default = "root";
              description = "The user to run the backup job as";
            };
            vol_label = mkOption {
              type = str;
              default = "";
              description = "The volume label of the backup device (eg. 'luks-samt7')";
            };
            volumes = mkOption {
              type = attrsOf (submodule {
                options = {
                  enable = mkOption {
                    type = bool;
                    default = true;
                    description = "Whether to backup from this partition/subvolume";
                  };
                  exclusions = mkOption {
                    type = listOf str;
                    description = "A list of paths to exclude from the partition/subvolume backup";
                  };
                  mount = mkOption {
                    type = path;
                    description = "The mount path of the partition/subvolume";
                  };
                  paths = mkOption {
                    type = listOf str;
                    description = "A list of paths to backup from the partition/subvolume";
                  };
                };
              });
            };
          };
        });
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages =
      with pkgs;
      [
        libnotify # Library that sends desktop notifications
        rclone # sync files and directories to and from major cloud storage
      ]
      ++ customScripts; # Merge the generated scripts into your packages

    services.restic = {
      backups = mapAttrs (
        name: job:
        mkMerge [
          commonConfig
          job.localConfig
          {
            # NB: this command has been moved to serviceConfig.ExecCondition, see below
            # backupPrepareCommand = if isDiskJob then diskPrepare else cloudPrepare;
            backupCleanupCommand = # bash
              concatMapAttrsStringSep "\n" (
                vol: pth:
                let
                  # the escaped mount point of the pre-backup snapshot
                  subvolMount = replaceStrings [ "//" ] [ "/" ] "${pth.mount}/${vol}";
                in
                optionalString pth.enable ''
                  if [ -e ${subvolMount} ]; then 
                   ${pkgs.btrfs-progs}/bin/btrfs subvolume delete ${subvolMount}
                  fi
                ''
              ) job.volumes
              + "\n"
              # + ''
              #   # 1. Stop the session first to generate the latest .backup label
              #   ${pkgs.systemd}/bin/systemctl stop postgres-backup-session.service
              # ''
              # bash
              + ''
                # 2. NOW clean up the WAL archive
                # WAL Archive Cleanup
                # Keep the 5th most recent label, effectively keeping ~5 hours of logs
                ARCHIVE_DIR="/var/backup/postgresql/archive"
                # This now sees the NEWEST .backup file created by the command above
                OLDEST_BACKUP_FILE=$(ls -1t $ARCHIVE_DIR/*.backup 2>/dev/null | sed -n '5p')

                if [ -n "$OLDEST_BACKUP_FILE" ]; then
                  # Extract just the filename for pg_archivecleanup
                  CLEANUP_TARGET=$(basename "$OLDEST_BACKUP_FILE")
                  ${config.services.postgresql.package}/bin/pg_archivecleanup -d "$ARCHIVE_DIR" "$CLEANUP_TARGET"
                fi
              '';

            # Patterns to exclude when backing up
            exclude = concatLists (
              mapAttrsToList (
                vol: pth:
                if pth.enable then
                  map (exc: replaceStrings [ "//" ] [ "/" ] "${pth.mount}/${vol}/${exc}") pth.exclusions
                else
                  [ ]
              ) job.volumes
            );
            passwordFile = config.sops.secrets."users/${username}/restic-${name}".path;
            # paths to back up
            paths = concatLists (
              mapAttrsToList (
                vol: pth:
                if pth.enable then
                  map (p: replaceStrings [ "//" ] [ "/" ] "${pth.mount}/${vol}/${p}") pth.paths
                else
                  [ ]
              ) job.volumes
            );
            repository = "${job.repo}${backupHome}";
            user = "${job.user}";
          }
        ]
      ) enabledJobs;
    };

    sops.secrets = mapAttrs' (
      name: job:
      nameValuePair "users/${username}/restic-${name}" {
        # encryption password for each restic backup job
        sopsFile = "${secrets_path}/secrets/apps/restic.yaml";
      }
    ) enabledJobs;

    systemd.services = mkMerge [
      # LAYER 1: Base configuration for ALL enabled jobs
      (mapAttrs' (
        name: job:
        let
          isDiskJob = (job.vol_label != "");
          logFile = "/var/log/restic-pg-prep.log";
          notifyEnabled = cfg.desktopNotifications || cfg.ntfy.enable;

          backupPrep =
            let
              dbs = config.services.postgresqlBackup.databases;
              pgPkg = config.services.postgresql.package;
              pgVolumeName = "@vlpostgres";
              pgVolumeMount = "/var/lib/postgresql";
            in
            # bash
            ''
              echo "--- Backup Prep Started $(date) ---" > ${logFile}
              START_TIME=$(date +%s)


              # CLEANUP: Delete stale snapshots before starting
              echo "Cleaning up old snapshots..." >> ${logFile}
              ${concatMapAttrsStringSep "\n" (
                vol: pth:
                let
                  subvolMount = replaceStrings [ "//" ] [ "/" ] "${pth.mount}/${vol}";
                in
                optionalString pth.enable ''
                  if [ -e "${subvolMount}" ]; then
                    ${pkgs.btrfs-progs}/bin/btrfs subvolume delete "${subvolMount}" >> ${logFile} 2>&1
                  fi
                ''
              ) job.volumes}

              # ATOMIC DATABASE SESSION
              echo "Starting PostgreSQL backup session..." >> ${logFile}
              echo "(NB: If there is a 'collation version mismatch' warning," >> ${logFile}
              echo "run the 'pg-fix-collation' script to rebuild indexes with the new glibc system library.)" >> ${logFile}

              label_file=$(mktemp)
              spcmap_file=$(mktemp)

              if ! ${pgPkg}/bin/psql -U postgres >> ${logFile} 2>&1 <<EOF
              SELECT pg_backup_start('restic-snap'); 

              ${concatMapAttrsStringSep "\n" (
                vol: pth:
                let
                  # the escaped mount point of the subvolume snapshot
                  subvolMount = replaceStrings [ "//" ] [ "/" ] "${pth.mount}/${vol}";
                in
                optionalString pth.enable "\\! ${pkgs.btrfs-progs}/bin/btrfs subvolume snapshot -r ${pth.mount} ${subvolMount}"
              ) job.volumes}

              -- \! tells psql to run a shell command
              \! ${pkgs.restic}/bin/restic unlock

              SELECT * FROM pg_backup_stop() \gset bkp_
              \o $label_file
              \qecho :bkp_labelfile
              \o
              \o $spcmap_file
              \qecho :bkp_spcmapfile
              \o
              EOF
                then
                  echo "ERROR: PostgreSQL session failed!" >> ${logFile}
                  rm -f "$label_file" "$spcmap_file"
                  # Notify user on failure (using your existing WAYLAND_ENV logic)
                  ${optionalString cfg.desktopNotifications ''
                    /run/wrappers/bin/sudo -u ${username} env $WAYLAND_ENV \
                    ${pkgs.zenity}/bin/zenity --error --title="Backup Error" --text="PostgreSQL snapshot session failed. Check ${logFile}"
                  ''}
                  exit 1
                fi

              # Write backup_label / tablespace_map into the PGDATA snapshot only
              pg_snap_path="${replaceStrings [ "//" ] [ "/" ] "${pgVolumeMount}/${pgVolumeName}"}"

              if [ -d "$pg_snap_path" ]; then
                ${pkgs.btrfs-progs}/bin/btrfs property set -f "$pg_snap_path" ro false
                install -m 0600 -o postgres -g postgres "$label_file" "$pg_snap_path/backup_label"
                install -m 0600 -o postgres -g postgres "$spcmap_file" "$pg_snap_path/tablespace_map"
                if ! ${pkgs.btrfs-progs}/bin/btrfs property set -f "$pg_snap_path" ro true; then
                  echo "ERROR: failed to re-lock $pg_snap_path as read-only!" >> ${logFile}
                  logger -t postgres-backup -p err "Snapshot $pg_snap_path left writable after backup_label write"
                fi
                echo "backup_label written to $pg_snap_path" >> ${logFile}
              else
                echo "WARNING: PGDATA snapshot not found at $pg_snap_path — backup_label not written" >> ${logFile}
              fi

              rm -f "$label_file" "$spcmap_file"

              # VERIFICATION LOOP: Check if snapshots exist
              echo "Verifying new snapshots..." >> ${logFile}
              ${concatMapAttrsStringSep "\n" (
                vol: pth:
                let
                  subvolMount = replaceStrings [ "//" ] [ "/" ] "${pth.mount}/${vol}";
                in
                optionalString pth.enable ''
                  [ -d "${subvolMount}" ] || { echo "ERROR: ${subvolMount} missing!" >> ${logFile}; exit 1; }
                ''
              ) job.volumes}

              # RUN LOGICAL PSQL DUMPS
              ${concatMapStringsSep "\n" (
                db: "${pkgs.systemd}/bin/systemctl start postgresqlBackup-${db}.service >> ${logFile} 2>&1"
              ) dbs}

              END_TIME=$(date +%s)
              DURATION=$((END_TIME - START_TIME))
              echo "Backup Prep Finished Successfully in $DURATION seconds." >> ${logFile}
            '';

          # Logic specifically for USB/Disk jobs
          diskPrepare =
            let
              # The actual mount point (parent of the repo folder)
              mountPath = "/run/media/${username}/${job.vol_label}";
              # Set your threshold (e.g., 90% full)
              threshold = 90;
            in
            pkgs.writeShellScriptBin "diskPrepare" # bash
              ''
                      # MOUNT GUARD: Check if the path is actually a mount point
                      if ! ${pkgs.util-linux}/bin/mountpoint -q "${mountPath}"; then
                        echo "ERROR: ${mountPath} is not a mount point. Aborting to save root partition."
                        # Exit with 255 so systemd "ExecCondition" knows the 'preparation' failed
                        exit 255
                      fi

                      # DISK SPACE CHECK
                      # This checks the mount point of your USB drive
                      DISK_USAGE=$(df --output=pcent "${mountPath}" | tail -1 | tr -dc '0-9')
                      echo "USB Disk Usage: $DISK_USAGE%" >> ${logFile}

                      if [ "$DISK_USAGE" -gt ${toString threshold} ]; then
                        echo "WARNING: USB Disk is $DISK_USAGE% full!" >> ${logFile}
                        /run/wrappers/bin/sudo -u ${username} env $WAYLAND_ENV \
                          ${pkgs.zenity}/bin/zenity --warning --title="Disk Space Warning" \
                          --text="USB Drive is $DISK_USAGE% full. Backup may fail." --timeout=10 &
                      fi

                      # Identify the user's environment
                      # We need to tell Zenity WHERE to show up.
                      USER_ID=$(id -u ${username})

                      # AUTO-DETECT WAYLAND SOCKET
                      # This finds wayland-0, wayland-1, etc., dynamically
                      WAYLAND_SOCKET=$(ls /run/user/$USER_ID/wayland-* | head -n 1 | xargs basename)

                      # We define the Wayland environment once to keep things clean
                      # Note: wayland-0 is the default for the first logged-in user
                      # We add DBUS_SESSION_BUS_ADDRESS explicitly to fix the "Transport" error
                      WAYLAND_ENV="WAYLAND_DISPLAY=$WAYLAND_SOCKET XDG_RUNTIME_DIR=/run/user/$USER_ID XDG_CURRENT_DESKTOP=GNOME GDK_BACKEND=wayland XDG_SESSION_TYPE=wayland DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$USER_ID/bus"

                      # Run Zenity as the user and capture the exit code
                      # --question: creates a Yes/No dialog
                      # --timeout: automatically continues after 30 seconds
                      # NB: USE THE SUDO WRAPPER ON NIXOS, because "sudo needs setuid to work, 
                      # but the package itself in nixpkgs can’t have it"
                      if /run/wrappers/bin/sudo -u ${username} env $WAYLAND_ENV \
                        ${pkgs.zenity}/bin/zenity --question --title="Backup: ${name}" \
                        --text="USB Disk '${job.vol_label}' detected. Start backup?" --timeout=30; then
                          ZEN_EXIT=$?
                        else
                          ZEN_EXIT=$?
                      fi  

                      # Evaluate the Exit Code
                      # 0 = Yes, 5 = Timeout. We proceed for both.
                      if [ "$ZEN_EXIT" -eq 0 ] || [ "$ZEN_EXIT" -eq 5 ]; then
                        if [ "$ZEN_EXIT" -eq 5 ]; then
                          echo "Zenity timed out. Proceeding with backup by default..."
                          else
                            echo "User clicked YES. Starting backup..."
                        fi

                      # BACKUP AND ENCRYPT LUKS HEADERS
                      # code adapted from https://oneuptime.com/blog/post/2026-03-04-backup-restore-luks-headers-rhel-9/view
                      LUKS_DIR="/var/backup/luks"
                      DATE=$(date +%Y%m%d)
                      RETENTION_DAYS=90
                      mkdir -p "$LUKS_DIR"

                      # Back up headers for all LUKS devices
                      for dev in $(blkid -t TYPE=crypto_LUKS -o device 2>/dev/null); do
                        SAFE_NAME=$(echo "$dev" | tr '/' '_')
                        HEADER_FILE="''${LUKS_DIR}/luks-header''${SAFE_NAME}-''${DATE}.img.enc"
                        INFO_FILE="''${LUKS_DIR}/luks-info''${SAFE_NAME}-''${DATE}.txt"

                        echo "Backing up and encrypting header for $dev..."

                        # backup and encrypt the luks headers using openssl
                        cryptsetup luksHeaderBackup "$dev" --header-backup-file - | openssl enc -aes-256-cbc -pbkdf2 -iter 600000 -pass file:${
                          config.sops.secrets."users/${username}/t7-ssl-encpass".path
                        } -out "$HEADER_FILE"

                        if [ $? -eq 0 ]; then
                          logger -t luks-backup "Backed up   LUKS header for $dev"
                        else
                          logger -t luks-backup -p err "Fa  iled to back up LUKS header for $dev"
                        fi

                        # Save device information
                        {
                          echo "LUKS Header Backup Informa  tion"
                          echo "==========================  ===="
                          echo "Date: $(date)"
                          echo "Device: $dev"
                          echo "Hostname: $(hostname)"
                          echo ""
                          echo "--- blkid output ---"
                          blkid "$dev"
                          echo ""
                          echo "--- LUKS Dump ---"
                          cryptsetup luksDump "$dev"
                          echo ""
                          echo "--- lsblk output ---"
                          lsblk "$dev"
                        } > "$INFO_FILE"

                        echo "  Header: $HEADER_FILE"
                        echo "  Info:   $INFO_FILE"

                      echo "All LUKS headers backed up to $LUKS_DIR"

                      # Clean up old luks header backups
                      find "$LUKS_DIR" -name "luks-header*.img.enc" -mtime +''${RETENTION_DAYS} -delete

                      END_TIME=$(date +%s)
                      DURATION=$((END_TIME - START_TIME))
                      echo "Backup Prep Finished Successfully in $DURATION seconds." >> ${logFile}

                      ${backupPrep}
                    else
                      # If exit code is 1 (User clicked NO) or anything else (ESC/Closed window), exit with status 1
                      # inside a systemd "ExecCondition" (see below) so the service doesn't "fail," it just skips.
                      echo "User explicitly cancelled (Exit Code: $ZEN_EXIT). Skipping backup."
                      exit 1
                    fi

                  # BACKUP AND ENCRYPT LUKS HEADERS
                  # code adapted from https://oneuptime.com/blog/post/2026-03-04-backup-restore-luks-headers-rhel-9/view
                  LUKS_DIR="/var/backup/luks"
                  DATE=$(date +%Y%m%d)
                  RETENTION_DAYS=90
                  mkdir -p "$LUKS_DIR"

                  # Back up headers for all LUKS devices
                  for dev in $(blkid -t TYPE=crypto_LUKS -o device 2>/dev/null); do
                    SAFE_NAME=$(echo "$dev" | tr '/' '_')
                    HEADER_FILE="''${LUKS_DIR}/luks-header''${SAFE_NAME}-''${DATE}.img.enc"
                    INFO_FILE="''${LUKS_DIR}/luks-info''${SAFE_NAME}-''${DATE}.txt"

                    echo "Backing up and encrypting header for $dev..."

                    # backup and encrypt the luks headers using openssl
                    cryptsetup luksHeaderBackup "$dev" --header-backup-file - | openssl enc -aes-256-cbc -pbkdf2 -iter 600000 -pass file:${
                      config.sops.secrets."users/${username}/t7-ssl-encpass".path
                    } -out "$HEADER_FILE"

                    if [ $? -eq 0 ]; then
                      logger -t luks-backup "Backed up LUKS header for $dev"
                    else
                      logger -t luks-backup -p err "Failed to back up LUKS header for $dev"
                    fi

                    # Save device information
                    {
                      echo "LUKS Header Backup Information"
                      echo "=============================="
                      echo "Date: $(date)"
                      echo "Device: $dev"
                      echo "Hostname: $(hostname)"
                      echo ""
                      echo "--- blkid output ---"
                      blkid "$dev"
                      echo ""
                      echo "--- LUKS Dump ---"
                      cryptsetup luksDump "$dev"
                      echo ""
                      echo "--- lsblk output ---"
                      lsblk "$dev"
                    } > "$INFO_FILE"

                    echo "  Header: $HEADER_FILE"
                    echo "  Info:   $INFO_FILE"

                  done

                  echo ""
                  echo "All LUKS headers backed up to $LUKS_DIR"

                  # Clean up old luks header backups
                  find "$LUKS_DIR" -name "luks-header*.img.enc" -mtime +''${RETENTION_DAYS} -delete

                  END_TIME=$(date +%s)
                  DURATION=$((END_TIME - START_TIME))
                  echo "Backup Prep Finished Successfully in $DURATION seconds." >> ${logFile}

                  ${backupPrep}
                else
                  # If exit code is 1 (User clicked NO) or anything else (ESC/Closed window), exit with status 1
                  # inside a systemd "ExecCondition" (see below) so the service doesn't "fail," it just skips.
                  echo "User explicitly cancelled (Exit Code: $ZEN_EXIT). Skipping backup."
                  exit 1
                fi
              '';
          # Logic for Cloud/Other jobs (No popup, just snapshots)
          cloudPrepare =
            pkgs.writeShellScriptBin "cloudPrepare" # bash
              ''
                ${backupPrep}
              '';
        in
        nameValuePair "restic-backups-${name}" {
          serviceConfig = {
            # ExecCondition: with exit code 1 through 254 (inclusive),
            # the remaining commands are skipped but the unit is not marked as failed
            # Choose the right preparation script based on job type
            ExecCondition =
              if isDiskJob then "${diskPrepare}/bin/diskPrepare" else "${cloudPrepare}/bin/cloudPrepare";
          };
          # Universal notification triggers
          onSuccess = [
            "restic-check-${name}.service"
          ]
          ++ (optional cfg.desktopNotifications "notify-backup-success-${name}.service");
          onFailure = optional cfg.desktopNotifications "notify-backup-failed-${name}.service";
          path = with pkgs; [
            coreutils
            cryptsetup
            findutils
            hostname-debian
            openssl
            util-linux
          ];
        }
      ) enabledJobs)

      # LAYER 2: Extra "Mount Logic" specifically for USB disk jobs
      (mapAttrs' (
        name: job:
        nameValuePair "restic-backups-${name}" {
          # bindsTo tells systemd: "The thing I depend on is gone, I should stop immediately."
          bindsTo = [ "${utils.escapeSystemdPath job.repo}.mount" ];
          after = [ "${utils.escapeSystemdPath job.repo}.mount" ];
          wantedBy = [ "${utils.escapeSystemdPath job.repo}.mount" ];
        }
      ) diskJobs)

      # LAYER 3: The Success Notification Service definition
      (mkIf cfg.desktopNotifications (
        mapAttrs' (
          name: job:
          nameValuePair "notify-backup-success-${name}" {
            enable = true;
            description = "Notify on successful backup";
            serviceConfig = {
              Type = "oneshot";
              User = "${username}";
            };
            script = mkNotify {
              runAsUser = username; # This triggers the sudo wrapper
              title = "Restic Backup";
              msg = "Job '${name}' finished successfully. You can unplug the drive.";
            };
          }
        ) enabledJobs
      ))

      # LAYER 4: The Failure Notification Service definition
      # send desktop notifications about failed backups using libnotify
      (mkIf cfg.desktopNotifications (
        mapAttrs' (
          name: job:
          nameValuePair "notify-backup-failed-${name}" {
            enable = true;
            description = "Notify on failed backup";
            serviceConfig = {
              Type = "oneshot";
              User = "${username}";
            };
            script = mkNotify {
              runAsUser = username; # This triggers the sudo wrapper
              urgency = "critical";
              icon = "error";
              timeout = 0; # Stays on screen until clicked
              title = "Backup failed";
              # We use a subshell to grab the journal logs for the message
              msg = "$(journalctl -u restic-backups-${name} -n 5 -o cat)";
            };
          }
        ) enabledJobs
      ))

      # LAYER 5: Rotating restic check (read-data-subset cycles through 1/7 ... 7/7)
      (mapAttrs' (
        name: job:
        nameValuePair "restic-check-${name}" {
          enable = true;
          description = "Restic rotating integrity check for ${name}";
          serviceConfig = {
            Type = "oneshot";
            User = job.user;
          };
          environment = {
            RESTIC_REPOSITORY = config.services.restic.backups.${name}.repository;
          }
          // lib.optionalAttrs (config.services.restic.backups.${name}.rcloneConfigFile != null) {
            RCLONE_CONFIG = config.services.restic.backups.${name}.rcloneConfigFile;
          };
          script = ''
            STATE_DIR="/var/lib/restic-check"
            STATE_FILE="$STATE_DIR/${name}.index"
            TOTAL=${toString job.checkParts}

            ${pkgs.coreutils}/bin/mkdir -p "$STATE_DIR"

            # Read the last index, defaulting to 0 if file doesn't exist
            if [ -f "$STATE_FILE" ]; then
              LAST=$(${pkgs.coreutils}/bin/cat "$STATE_FILE")
            else
              LAST=0
            fi

            # Advance, wrapping back to 1 after TOTAL
            NEXT=$(( (LAST % TOTAL) + 1 ))

            echo "Running restic check --read-data-subset ''${NEXT}/''${TOTAL}"
            # fail explicitly, even though "set -e" is auto-added by the nixos script wrapper
            RESTIC_PASSWORD_FILE="${config.sops.secrets."users/${username}/restic-${name}".path}" \
              ${pkgs.restic}/bin/restic check \
                --with-cache \
                --read-data-subset "''${NEXT}/''${TOTAL}" \
                || { echo "restic check failed! Index not advanced."; exit 1; } 

            # Only persist the new index if the check succeeded
            echo "$NEXT" > "$STATE_FILE"
          '';
          # For disk jobs: don't outlive the mount
          bindsTo = lib.optional (job.vol_label != "") "${utils.escapeSystemdPath job.repo}.mount";
          after = lib.optional (job.vol_label != "") "${utils.escapeSystemdPath job.repo}.mount";
        }
      ) enabledJobs)

      (mapAttrs' (
        name: job:
        nameValuePair "rclone-sync-${name}" {
          enable = true;
          description = "Sync backups to the cloud with rclone";
          serviceConfig = {
            # Only run if the repo config is actually reachable
            ExecCondition = "${pkgs.coreutils}/bin/test -f ${job.repo}/${backupHome}/config";
            ExecStopPost =
              pkgs.writeShellScript "notify-rclone-skipped" # bash
                ''
                  # SERVICE_RESULT is set to 'exec-condition' if ExecCondition fails
                  if [ "$SERVICE_RESULT" = "exec-condition" ]; then
                    ${mkNotify {
                      runAsUser = username; # This triggers the sudo wrapper
                      title = "Backup Skipped";
                      msg = "USB Drive or backup repo not found at ${job.repo}. Sync cancelled.";
                      icon = "drive-harddisk";
                      urgency = "critical";
                      timeout = 0; # Stays on screen until clicked
                    }}
                  fi
                '';
            Type = "oneshot";
            # User = "${username}";
            User = "root";
            # Systemd creates /var/log/rclone and gives ${username} write access
            LogsDirectory = "rclone";
          };
          script = # bash
            ''
              # Use a timestamp so every backup has its own unique log file
              TIMESTAMP=$(date +%Y-%m-%d_%H-%M-%S)
              LOGFILE="/var/log/rclone/sync-$TIMESTAMP.log"

              # copy the local restic backup to the cloud (backblaze b2)
              # NB: checkers and transfers were decreased from 100 for better connectivity
              ${pkgs.rclone}/bin/rclone --config="/home/${username}/.config/rclone/rclone.conf" \
                --log-level INFO --log-file=$LOGFILE \
                --b2-hard-delete --checkers 50 --transfers 50 \
                --stats 2m --order-by size,mixed,75 --max-backlog 10000 --progress --retries 1 --fast-list \
                sync "${job.repo}/${backupHome}" b2:${hostname}-g14/restic/
            '';
        }
      ) diskJobs)
    ];

    systemd.timers = mapAttrs' (
      name: job:
      nameValuePair "rclone-sync-${name}" {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          # Run every Monday at 3:00 AM
          OnCalendar = "Monday *-*-* 03:00:00";
          # If the computer was off at 3 AM, run it as soon as we boot up
          Persistent = true;
          # Spread the load (if you have multiple jobs)
          RandomizedDelaySec = "1h";
        };
      }
    ) diskJobs;

    systemd.tmpfiles.rules = [
      # Type  Path                  Mode  User        Group       Age  Argument
      # clean up the rclone log files periodically
      "d      /var/log/rclone       0755  ${username} root        30d  -"
      # failsafe to fix permissions if necessary (the script already creates the directory)
      "d      /var/lib/restic-check 0700  root        root        -    -"
    ];

    # Ensure home-manager sops.templates."rclone.conf" is created even when
    # ${username} isn't logged in via SSH at 3:00 AM
    users.users."${username}" = {
      linger = true;
    };
  };
}
