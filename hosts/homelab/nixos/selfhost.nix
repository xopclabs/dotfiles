{ config, lib, inputs, ... }:

{
    imports = [ 
        ../../../nixos-modules/selfhost/default.nix
    ];
    
    config.homelab = {

        # Dynamic DNS
        ddns = {
            enable = true;
            providers = {
                noip = {
                    updateInterval = "15min";
                    bootDelay = "5min";
                };
                afraid = {
                    updateInterval = "15min";
                    bootDelay = "5min";
                };
                duckdns = {
                    updateInterval = "15min";
                    bootDelay = "5min";
                };
            };
        };

        # Reverse proxy
        traefik = {
            enable = true;
            dashboardSubdomain = "traefik.vm.local";
            certificateDomains = [
                {
                    # VM services
                    main = "*.vm.local.$DOMAIN";
                    sans = [ "vm.local.$DOMAIN" ];
                }
                {
                    # Orange-Pi services 
                    main = "*.pi.local.$DOMAIN";
                    sans = [ "pi.local.$DOMAIN" ];
                }
                {
                    # Top-level local services
                    main = "*.local.$DOMAIN";
                    sans = [ "local.$DOMAIN" ];
                }
            ];
            routes = [
                {
                    name = "proxmox";
                    subdomain = "proxmox.local";
                    backendUrl = "https://192.168.254.20:8006";
                    insecureSkipVerify = true;
                }
                {
                    name = "scrutiny";
                    subdomain = "smart.local";
                    backendUrl = "http://192.168.254.21:8080";
                }
                {
                    name = "incus";
                    subdomain = "incus.local";
                    backendUrl = "https://192.168.254.100:8443";
                    clientCert = "incus";  # Uses traefik/client-certs/incus/{cert,key} from sops
                }
            ];
            # Client certificates for mTLS backends
            clientCerts.incus = {
                insecureSkipVerify = true;  # Incus uses self-signed server cert
            };
        };

        # High availability
        keepalived = {
            enable = true;
            virtualIP = "192.168.254.99";
            interface = "ens18";
            priority = 150;
        };

        # DNS    
        pihole_unbound = {
            enable = true;
            pihole = {
                firewall = {
                    dns = true;
                    dhcp = true;
                    webserver = false;
                };
                subdomain = "pihole.vm.local";
                socksProxy = "socks5h://127.0.0.1:10808";
            };
            unbound = {
                forwardUpstream = true;
                # Quad9 returns flaky Fastly POPs for cache.nixos.org from Russia
                # Use Cloudflare over TLS so ISP DNS injection cannot forge responses
                forwardTlsUpstream = true;
                upstreamServers = [
                    "1.1.1.1@853#cloudflare-dns.com"
                    "1.0.0.1@853#cloudflare-dns.com"
                ];
            };
        };

        # VPN
        wireguard = {
            enable = true;
            listenPort = 51820;
            serverIP = "10.250.250.1/24";
            subnet = "10.250.250.0/24";
            externalInterface = "ens18";
            peers = {
                vps = {
                    publicKey = "HK4EezS2UTm64clhYLBa4QHAN/0ad/eyfv14N2ffnyA=";
                    allowedIPs = [ "10.250.250.2/32" ];
                };
                pavel = {
                    publicKey = "h/zTkj0tEVTYjJYZ3mvNLBblkKD9XMq7UpR03dlWSxo=";
                    allowedIPs = [ "10.250.250.3/32" ];
                };
                pavel-pc = {
                    publicKey = "dgkPzUZ+R3ODZWzY46DROU7VOOvuvndJucQlWEu0UV0=";
                    allowedIPs = [ "10.250.250.4/32" ];
                };
                tv = {
                    publicKey = "HrTCQLCg8TBAm/9+VfiOijQ17jRO18DrSyj+a/cpgDw=";
                    allowedIPs = [ "10.250.250.5/32" ];
                };
                friend = {
                    publicKey = "Rei42zgS2gGIgzcqQq1mwAsKBvc1ZG/YI2+W7fN5+Ec=";
                    allowedIPs = [ "10.250.250.6/32" ];
                };
                dad = {
                    publicKey = "oeVcaSF66inhr7nLpofaYeqUL3+rtH/tAaiK8HJn2nY=";
                    allowedIPs = [ "10.250.250.7/32" ];
                };
                mom = {
                    publicKey = "Q078G6FBL9iynVRuuQutVRIOWHIEV9NRr9pUWjfV7AE=";
                    allowedIPs = [ "10.250.250.8/32" ];
                };
                player = {
                    publicKey = "fKfKXEK6U7RZtaYLrmLG8UCbR4o3xvT1joS8hEZUGHU=";
                    allowedIPs = [ "10.250.250.9/32" ];
                };
                pavel-deck = {
                    publicKey = "x3dOhPW67b4CzC8mdXXhP5RhruapLnoS+DyvcZ/dGGg=";
                    allowedIPs = [ "10.250.250.10/32" ];
                };
                pavel-laptop = {
                    publicKey = "5dHbRApQLj6rgDGmLrX/FByKnaZajACCxVajx/IelVQ=";
                    allowedIPs = [ "10.250.250.11/32" "192.168.1.155/32" ];
                };
                apartment-pi = {
                    publicKey = "dq3knp1EIUCPihHuhIb/ntNFaIzDS40AnAwhYlamj0s=";
                    allowedIPs = [ "10.250.250.12/32" ];
                };
                mom-second-phone = {
                    publicKey = "iEjBLq2XswdkmqnkQvABSiqUIgrieA+NId1bKk5sN20=";
                    allowedIPs = [ "10.250.250.13/32" ];
                };
            };
            socks5Proxy = {
                enable = true;
                host = "127.0.0.1";
                port = 10808;
            };
        };

        # Log dashboards and home automation
        telemetry.server.enable = true;
        grafana = {
            enable = true;
            subdomain = "grafana.vm.local";
        };

        # Dashboard
        glance = {
            enable = true;
            subdomain = "vm.local";
            services = [
                {
                    title = "Home Assistant";
                    subdomain = "home.laptop.remote";
                    icon = "si:homeassistant";
                    group = "Services";
                }
                {
                    title = "Catprinter";
                    subdomain = "catprinter.laptop.remote";
                    icon = "mdi:printer";
                    group = "Services";
                }
                {
                    title = "Proxmox";
                    subdomain = "proxmox.local";
                    icon = "si:proxmox";
                    group = "Other";
                }
                {
                    title = "Scrutiny";
                    subdomain = "smart.local";
                    icon = "mdi:harddisk";
                    group = "Other";
                }
                {
                    title = "Incus";
                    subdomain = "incus.local";
                    icon = "mdi:server-network";
                    group = "Other";
                }
            ];
            clock.count = 4;
            markets.count = 4;
        };

        # Torrents
        transmission = {
            enable = true;
            subdomain = "torrent.vm.local";
        };

        # Media automation
        arr-stack = {
            enable = true;

            radarr.subdomain = "movies.vm.local";
            sonarr.subdomain = "tv.vm.local";

            lidarr.subdomain = "music.vm.local";

            jellyfin.subdomain = "jellyfin.vm.local";
            jellyfin.openFirewall = true;
            jellyfin.publicSubdomain = "jellyfin";


            jellyseerr.subdomain = "request.vm.local";
            jellyseerr.proxy = false;  # Proxy is configured in jellyseerr itself

            bazarr.subdomain = "subtitles.vm.local";

            cleanuparr.subdomain = "cleanuparr.vm.local";
            huntarr.subdomain = "huntarr.vm.local";
            huntarr.enable = false;

            prowlarr.subdomain = "prowlarr.vm.local";
            flaresolverr.subdomain = "flaresolverr.vm.local";

            soulseek = {
                slskd = {
                    subdomain = "soulseek.vm.local";
                    openFirewall = true;
                };

                soularr.enable = true;

                soulsync = {
                    enable = true;
                    stagingDir = "/mnt/raid_pool/shared/drop/soulsync";
                    subdomain = "soulsync.vm.local";
                    proxy = true;
                };
            };

            navidrome.subdomain = "navidrome.vm.local";

            lrcget = {
                enable = true;
                tryEmbedLyrics = true;
            };
        };

        # Subscription tracking
        wallos = {
            enable = true;
            subdomain = "subscriptions.vm.local";
        };

        # Ebook management
        booklore = {
            enable = true;
            subdomain = "books.vm.local";
        };

        # Push notifications
        ntfy = {
            enable = true;
            subdomain = "ntfy.vm.local";
        };

        # Local LLM API
        ollama = {
            enable = false;
            subdomain = "ollama.vm.local";
            modelsDir = "/mnt/raid_pool/ollama/models";
            loadModels = [ "qwen2.5:3b" ];
        };

        # Geolocation
        traccar = {
            enable = true;
            subdomain = "traccar.vm.local";
        };

        # Location tracking and route analysis
        reitti = {
            enable = true;
            subdomain = "reitti.vm.local";
            gps = {
                enable = true;
                authorizedKeys = [
                    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIP4ickpgvhJ9WAxmD1Eilflm6x0pgQT33zq5b2gslX2/ gpslogger@android"
                ];
            };
        };

        # Cloud storage
        nextcloud = {
            enable = true;
            subdomain = "cloud.vm.local";
        };

        # Photo management
        immich = {
            enable = true;
            subdomain = "photos.vm.local";
        };

        flight-logger = {
            enable = true;
            subdomain = "fpv.vm.local";

            archiveRoot = "/mnt/raid_pool/fpv/archive";
        };

        # Matrix messaging & voice/video calls
        matrix = {
            enable = true;
            subdomain = "matrix.vm.local";
            elementSubdomain = "element.vm.local";
            rtc.enable = true;
            ntfyBot.enable = true;
        };

        syncthing = {
            enable = true;
            subdomain = "syncthing.vm.local";
            openDefaultPorts = false;
            settings.devices.pc.id = "PIMMINM-OZ2RB4W-GFD2RQA-3ZO3QKU-45KEUMG-QX24MBD-FRHD63M-L3P5KAK";
            folders = {
                music = {
                    path = config.metadata.selfhost.storage.media.musicDir;
                    label = "Music";
                    devices = [ "pc" ];
                };
            };
        };

        # Gaming servers
        minecraft = {
            enable = true;
            distantHorizons = {
                enable = true;
                bluemap = {
                    enable = true;
                    subdomain = "bluemap.vm.local";
                };
                backup = {
                    enable = true;
                    repo = "f176w76v@f176w76v.repo.borgbase.com:repo";
                };
            };
            beta = {
                enable = false;
            };
        };

        # Shadowing app
        shadowing = {
            enable = true;
            subdomain = "shadowing.vm.local";
            dataDir = "/mnt/raid_pool/shadowing";
            mediaDir = "/mnt/raid_pool/shared/media";
        };

        # Recipe management
        tandoor-recipes = {
            enable = true;
            subdomain = "recipes.vm.local";
        };

        # Drive health monitoring
        scrutiny = {
            # Disabled for now, not working due to running in a VM
            enable = false;
            subdomain = "drives.vm.local";
            devices = [ "/dev/sdb" "/dev/sdc" "/dev/sdd" "/dev/sde" ];
            # Daily at midnight
            collectorInterval = "0 0 * * *";
        };

        # Borg backups
        borgbackup = {
            enable = true;
            user = "root";

            defaults = {
                compression = "zstd";
                exclude = [
                    "/var/lib/docker/overlay2"
                    "/var/lib/containers/storage/overlay"
                    "*.tmp"
                    "*.cache"
                    "**/cache/**"
                    "**/Cache/**"
                ];
            };

            jobs = {
                services-state = {
                    paths = [ "/var/lib" ];
                    repo = "/mnt/backup_pool/backups/services-state";
                    schedule = "hourly";
                    prune.keep = { hourly = 12; daily = 7; };
                };
                services-state-borgbase = {
                    paths = [ "/var/lib" ];
                    repo = "whm3082m@whm3082m.repo.borgbase.com:repo";
                    schedule = "daily";
                    encryption.mode = "repokey-blake2";
                    prune.keep.daily = 2;
                };

                nextcloud = {
                    paths = [ "/mnt/raid_pool/nextcloud" ];
                    repo = "/mnt/backup_pool/backups/nextcloud";
                    schedule = "daily";
                    prune.keep = { daily = 2; weekly = 1; monthly = 1; };
                };
                nextcloud-borgbase = {
                    paths = [ "/mnt/raid_pool/nextcloud" ];
                    repo = "ag1ysfku@ag1ysfku.repo.borgbase.com:repo";
                    schedule = "daily";
                    prune.keep = { daily = 2; weekly = 1; monthly = 1; };
                };

                immich = {
                    paths = [ "/mnt/raid_pool/immich" ];
                    repo = "/mnt/backup_pool/backups/immich";
                    schedule = "daily";
                    prune.keep = { daily = 2; weekly = 1; monthly = 1; };
                };
                immich-borgbase = {
                    paths = [ "/mnt/raid_pool/immich" ];
                    repo = "oneh1984@oneh1984.repo.borgbase.com:repo";
                    schedule = "daily";
                    encryption.mode = "repokey-blake2";
                    prune.keep = { daily = 1; };
                };

                proxmox-backup = {
                    paths = [ "/mnt/raid_pool/proxmox-backup" ];
                    repo = "/mnt/backup_pool/backups/proxmox-backup";
                    schedule = "weekly";
                    compression = "none";
                    exclude = [];
                    prune.keep.weekly = 1;
                };
            };
        };
    };
}
