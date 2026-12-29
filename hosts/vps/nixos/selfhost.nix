{ config, lib, inputs, ... }:

{
    imports = [ 
        ../../../nixos-modules/selfhost/default.nix
    ];
    
    config.homelab = {
        cat-printer.share = {
            ingress.enable = true;
            relayAddress = "10.13.13.7";
        };

        # Essentials
        fail2ban = {
            enable = true;
        };

        autoUpdate = {
            enable = true;
            ntfy.enable = true;
            rebuildFlake = "/home/${config.metadata.user}/dotfiles/hosts/vps";
        };

        traefik = {
            enable = true;
            dashboardSubdomain = "traefik.vps.local";
            certificateDomains = [
                {
                    # Public services
                    main = "*.$DOMAIN";
                    sans = [ "$DOMAIN" ];
                }
                {
                    # VPS local network services
                    main = "*.vps.local.$DOMAIN";
                    sans = [ "vps.local.$DOMAIN" ];
                }
            ];
        };
        pihole_unbound = {
            enable = true;
            pihole = {
                firewall = {
                    dns = false;
                    dhcp = false;
                    webserver = false;
                };
                subdomain = "pihole.vps.local";
            };
        };

        vaultwarden = {
            enable = true;
            subdomain = "salt";
            mtls = {
	        enable = true;
	        p12PassphraseSopsKey = "vaultwarden/mtls/p12-passphrase";
            };
            backup = {
                enable = true;
                repo = "og0k9udz@og0k9udz.repo.borgbase.com:repo";
            };
        };

        ntfy = {
            enable = true;
            subdomain = "ntfy";
            unifiedPush.enable = true;
            matrixBot.enable = true;
            publishers.grafana-co2 = {
                topics = [ "co2-alerts" "telemetry-alerts" ];
                label = "Grafana telemetry alerts";
                tokenSopsFile = ../../../secrets/shared/selfhost.yaml;
            };
        };

        wallpaper-generator = {
            enable = true;
            subdomain = "wallpaper";
        };

        tinyfax = {
            enable = true;
            subdomain = "tinyfax";
            workstationPublishers = [ config.metadata.user ];
        };

        borgbackup = {
            enable = true;
            passphraseSopsFile = ../../../secrets/hosts/vps.yaml;
        };

        # VPN
        wireguard = {
            enable = true;
            listenPort = 12333;
            serverIP = "10.13.13.1/24";
            subnet = "10.13.13.0/24";
            externalInterface = "enp1s0";
            peers = {
                homelab = {
                    publicKey = "8XESi3lyv2L/CUtGyfB/dWAgFz97NcgJXKhVq5Xp5XU=";
                    allowedIPs = [ "10.13.13.2/32" ];
                };
                pavel = {
                    publicKey = "RxKN8Gt9RCmSzsKsscHoXmgjzr2h3RNNI1Q/a+mAuUw=";
                    allowedIPs = [ "10.13.13.3/32" ];
                };
                pavel-pc = {
                    publicKey = "UJxCs19JHUg/oFNT0r/htvMRtm7YaHna4XSsIZJJDgs=";
                    allowedIPs = [ "10.13.13.4/32" ];
                };
                mom = {
                    publicKey = "ciuO1DyKt1wBNkIxEPWKyLlDLamXE1ozOx8DzTR5E20=";
                    allowedIPs = [ "10.13.13.5/32" ];
                };
                laptop = {
                    publicKey = "VHMBB2baqDwjBInECiaVyukKisLM4QljEU80aw3xBG8=";
                    allowedIPs = [ "10.13.13.7/32" ];
                };
                dad = {
                    publicKey = "AlZDosZZo7I/UAumgtE4PMcAkGn6XyHDKeQMIZ5/mw8=";
                    allowedIPs = [ "10.13.13.6/32" ];
                };
            };
        };
    };
}
