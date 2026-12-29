{ config, lib, options, ... }:

with lib;
let
    cfg = config.homelab.tinyfax;
in
{
    options.homelab.tinyfax = {
        enable = mkEnableOption "Tinyfax sender and firmware publication";

        subdomain = mkOption {
            type = types.str;
            default = "tinyfax";
            description = "Public Traefik subdomain for the Tinyfax sender and firmware downloads.";
        };

        printDensityRecipients = mkOption {
            type = types.listOf (types.strMatching "[0-9a-f]{32}");
            default = [ ];
            description = "Recipient IDs embedded in the public sender bundle to enable print density controls.";
        };

        workstationPublishers = mkOption {
            type = types.listOf types.str;
            default = [ ];
            description = "Users allowed to publish development firmware tags to the VPS over SSH.";
        };
    };

    config = optionalAttrs (options.services ? tinyfax) (mkIf cfg.enable {
        services.tinyfax = {
            enable = true;
            inherit (cfg) printDensityRecipients workstationPublishers;
        };

        homelab.traefik.routes = mkIf config.homelab.traefik.enable [
            {
                name = "tinyfax-static";
                subdomain = cfg.subdomain;
                backendUrl = "http://127.0.0.1:${toString config.services.tinyfax.staticPort}";
                priority = 10;
            }
            {
                name = "tinyfax-publisher";
                subdomain = cfg.subdomain;
                backendUrl = "http://127.0.0.1:${toString config.services.tinyfax.publisherPort}";
                rule = "Host(`${cfg.subdomain}.$DOMAIN`) && Method(`POST`) && PathRegexp(`^/api/releases/v[A-Za-z0-9._-]{0,30}$`)";
                priority = 100;
            }
        ];
    });
}
