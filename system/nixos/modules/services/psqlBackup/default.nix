{
  config,
  lib,
  ...
}:
with lib;
let
  cfg = config.mettavi.system.services.postgresql;
in
{
  options.mettavi.system.services.postgresql = {
    backup = mkOption {
      type = types.bool;
      default = true;
      description = "Whether to enable db backup systemd services";
    };
  };

  config = mkIf (cfg.enable && cfg.backup) {
    services = {
      postgresqlBackup = {
        enable = true;
        # Backup all databases using pg_dumpall (incompatible with
        # 'postgresqlBackup.databases' option below)
        backupAll = config.services.postgresqlBackup.databases == [ ]; # boolean
        # restic dedupe works better without compression
        compression = "none";
        compressionLevel = 6;
        # databases are enabled per module (e.g. immich, paperless, etc.) rather than hard-coded here
        # databases = [ ];
        location = "/var/backup/postgresql";
        pgdumpOptions = "--clean --if-exists";
        pgdumpAllOptions = "";
        # execute with the restic service rather than scheduling
        startAt = "";
      };
    };
  };
}
