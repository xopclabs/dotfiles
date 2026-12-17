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
            description = "Flight-logger archive root on the FPV dataset.";
        };
    };

    config = lib.optionalAttrs (options.services ? flight-logger) (lib.mkIf cfg.enable {
        services.flight-logger = {
            enable = true;
            archiveRoot = cfg.archiveRoot;
            uploadUsers = [ config.metadata.user ];
            port = cfg.port;
        };

        homelab.traefik.routes = lib.mkIf config.homelab.traefik.enable [ {
            name = "flight-logger";
            subdomain = cfg.subdomain;
            backendUrl = "http://127.0.0.1:${toString cfg.port}";
        } ];

        systemd.services.flight-logger = {
            wants = [ "zfs-mount.service" ];
            after = [ "zfs-mount.service" ];
            # Refuse to use directories on the root filesystem if the dataset is missing.
            serviceConfig.ExecStartPre = "${pkgs.util-linux}/bin/findmnt -rn --source raid_pool/fpv --types zfs --mountpoint /mnt/raid_pool/fpv --output TARGET";
        };
    });
}
