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

        systemd.tmpfiles.settings.flight-logger = {
            "${cfg.archiveRoot}".d = { mode = "0750"; user = "root"; group = "flight-logger"; };
            "${cfg.archiveRoot}/inbox".d = { mode = "2770"; user = "flight-logger"; group = "flight-logger"; };
            "${cfg.archiveRoot}/raw".d = { mode = "0750"; user = "flight-logger"; group = "flight-logger"; };
        };

        systemd.services.flight-logger = {
            wants = [ "zfs-mount.service" ];
            after = [ "zfs-mount.service" "systemd-tmpfiles-setup.service" "systemd-tmpfiles-resetup.service" ];
            serviceConfig = {
                # Refuse to use directories on the root filesystem if the dataset is missing.
                ExecStartPre = "${pkgs.util-linux}/bin/findmnt -rn --source raid_pool/fpv --types zfs --mountpoint /mnt/raid_pool/fpv --output TARGET";
                UMask = lib.mkForce "0027";
            };
        };
    });
}
