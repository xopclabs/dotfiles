{ config, lib, options, pkgs, ... }:

let
    cfg = config.homelab.flight-logger;
in {
    options.homelab.flight-logger = {
        enable = lib.mkEnableOption "Flight-logger FPV archive";
        subdomain = lib.mkOption {
            type = lib.types.str;
            description = "Private Traefik subdomain for Flight-logger.";
        };
        port = lib.mkOption {
            type = lib.types.port;
            default = 18080;
            description = "Loopback HTTP port.";
        };
        archiveRoot = lib.mkOption {
            type = lib.types.str;
            description = "Path containing the inbox and raw directories.";
        };
    };

    config = lib.optionalAttrs (options.services ? flight-logger) (lib.mkIf cfg.enable {
        services.flight-logger = {
            enable = true;
            inbox = "${cfg.archiveRoot}/inbox";
            archive = "${cfg.archiveRoot}/raw";
            port = cfg.port;
        };

        homelab.traefik.routes = lib.mkIf config.homelab.traefik.enable [ {
            name = "flight-logger";
            subdomain = cfg.subdomain;
            backendUrl = "http://127.0.0.1:${toString cfg.port}";
        } ];

        users.users.${config.metadata.user}.extraGroups = [ "flight-logger" ];

        systemd.services.flight-logger-storage = {
            description = "Provision the FPV dataset and Flight-logger archive directories";
            requires = [ "zfs-import-raid_pool.service" ];
            after = [ "zfs-import-raid_pool.service" ];
            path = [ config.boot.zfs.package pkgs.coreutils pkgs.util-linux ];
            serviceConfig = {
                Type = "oneshot";
                RemainAfterExit = true;
            };
            script = let
                root = lib.escapeShellArg cfg.archiveRoot;
            in ''
                dataset=raid_pool/fpv
                mount_point=/mnt/raid_pool/fpv
                if ! zfs list -H -o name "$dataset" >/dev/null; then
                    zfs create -o mountpoint="$mount_point" -o overlay=off "$dataset"
                fi
                if [ "$(zfs get -H -o value mountpoint "$dataset")" != "$mount_point" ]; then
                    echo "Unexpected mountpoint for $dataset" >&2
                    exit 1
                fi
                if [ "$(zfs get -H -o value mounted "$dataset")" = no ]; then
                    zfs mount "$dataset"
                fi
                test "$(findmnt -rn -o SOURCE --mountpoint "$mount_point")" = "$dataset"
                install -d -o root -g flight-logger -m 0750 ${root}
                install -d -o flight-logger -g flight-logger -m 2770 ${root}/inbox
                install -d -o flight-logger -g flight-logger -m 0700 ${root}/raw
            '';
        };

        systemd.services.flight-logger = {
            requires = [ "flight-logger-storage.service" ];
            after = [ "flight-logger-storage.service" ];
        };
    });
}
