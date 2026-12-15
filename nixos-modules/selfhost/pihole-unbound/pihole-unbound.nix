{ config, lib, pkgs, ... }:

with lib;
let
    cfg = config.homelab.pihole_unbound;

    localZonesFile = "/var/lib/pihole/local-zones.conf";

    sortedLocalZones =
        sort (a: b: (stringLength a) > (stringLength b)) (attrNames cfg.localZones);

    orangePiZoneTargets = concatMapStringsSep "\n" (zone: "${zone}|${cfg.localZones.${zone}}") sortedLocalZones;

    sync-to-orangepi = pkgs.writeShellScriptBin "sync-to-orangepi" (
        replaceStrings [ "@LOCAL_ZONE_TARGETS@" ] [ orangePiZoneTargets ] (builtins.readFile ./sync-to-orangepi)
    );
in
{
    options.homelab.pihole_unbound = {
        enable = mkEnableOption "Pi-hole and Unbound DNS services";
        
        unbound = {
            forwardUpstream = mkOption {
                type = types.bool;
                default = true;
                description = ''
                    Forward DNS queries to upstream servers over DNS-over-TLS.
                    When true: queries are encrypted and sent to Quad9 (better privacy from ISP).
                    When false: Unbound performs recursive resolution directly to root servers (no third-party trust).
                '';
            };
            
            forwardTlsUpstream = mkOption {
                type = types.bool;
                default = true;
                description = "Use DNS-over-TLS for the default forward-zone upstreams.";
            };

            upstreamServers = mkOption {
                type = types.listOf types.str;
                default = [
                    "9.9.9.9@853#dns.quad9.net"
                    "149.112.112.112@853#dns.quad9.net"
                ];
                description = "Default upstream DNS servers (only used when forwardUpstream is true). Include @853#name when forwardTlsUpstream is true.";
            };
        };
        
        pihole = {
            subdomain = mkOption {
                type = types.str;
                description = "Subdomain for Pi-hole";
            };

            webPort = mkOption {
                type = types.str;
                default = "8080";
                description = "Port for Pi-hole web interface";
            };
            
            socksProxy = mkOption {
                type = types.nullOr types.str;
                default = null;
                example = "socks5h://127.0.0.1:10808";
                description = "SOCKS proxy for macvendor.db and gravity list downloads. Local FTL API calls bypass it.";
            };

            lists = mkOption {
                type = types.listOf (types.attrsOf types.str);
                default = [
                    {
                        url = "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts";
                        description = "Steven Black's unified hosts (ads + malware)";
                    }
                    {
                        url = "https://blocklistproject.github.io/Lists/ads.txt";
                        description = "BlocklistProject - Ads";
                    }
                    {
                        url = "https://blocklistproject.github.io/Lists/tracking.txt";
                        description = "BlocklistProject - Tracking";
                    }
                    {
                        url = "https://blocklistproject.github.io/Lists/malware.txt";
                        description = "BlocklistProject - Malware";
                    }
                    {
                        url = "https://blocklistproject.github.io/Lists/phishing.txt";
                        description = "BlocklistProject - Phishing";
                    }
                    {
                        url = "https://big.oisd.nl/domainswild";
                        description = "OISD Big List";
                    }
                    {
                        url = "file://${pkgs.writeText "youtube-history-allowlist" "s.youtube.com\n"}";
                        type = "allow";
                        description = "YouTube watch history";
                    }
                ];
                description = "Blocklists and allowlists for Pi-hole";
            };

            firewall = {
                dns = mkOption {
                    type = types.bool;
                    default = true;
                    description = "Open firewall for DNS";
                };
                dhcp = mkOption {
                    type = types.bool;
                    default = true;
                    description = "Open firewall for DHCP";
                };
                webserver = mkOption {
                    type = types.bool;
                    default = false;
                    description = "Open firewall for Webserver";
                };
            };
        };

        localZones = mkOption {
            type = types.attrsOf types.str;
            default = {
                "laptop.remote" = "laptop";
                "vm.local" = "homelab";
                "local" = "homelab";
                "pi.local" = "pi";
                "vps.local" = "vps";
                "alpha" = "alpha";
                "beta" = "beta";
                "" = "vps";
            };
            example = {
                "vm.local" = "homelab";
                "local" = "homelab";
                "pi.local" = "pi";
                "vps.local" = "vps";
                "alpha" = "alpha";
                "beta" = "beta";
                "" = "vps";
            };
            description = ''
                Private zones under $DOMAIN served only by Pi-hole (no public DNS).
                Values are short hostnames from the sops `hosts` file; IPs are read at
                runtime. List longer zones (e.g. `vps.local`) before the shorter `local`
                zone — dnsmasq uses longest suffix match, and a lone `local` rule would
                otherwise catch `traefik.vps.local.$DOMAIN`.
            '';
        };
    };

    config = mkIf cfg.enable {
        # Install sync script
        environment.systemPackages = [ sync-to-orangepi ];
        
        # Sops secret for domain name
        sops.secrets.domain = {
            sopsFile = ../../../secrets/shared/selfhost.yaml;
            owner = "unbound";
            mode = "0400";
            restartUnits = [ "unbound.service" "pihole-ftl.service" ];
        };

        sops.secrets.pihole_env = mkIf config.homelab.glance.enable {
            sopsFile = ../../../secrets/shared/selfhost.yaml;
            restartUnits = [ "pihole-ftl.service" "glance.service" ];
        };

        # Sops secret for custom hosts
        sops.secrets.hosts = {
            sopsFile = ../../../secrets/shared/selfhost.yaml;
            path = "/etc/dnsmasq.d/custom-hosts";
            owner = "root";
            group = "root";
            mode = "0644";
            restartUnits = [ "unbound.service" "pihole-ftl.service" ];
        };
        # Configure dnsmasq to use custom hosts file
        environment.etc."dnsmasq.d/custom-hosts.conf".text = ''
            addn-hosts=/etc/dnsmasq.d/custom-hosts
        '';
        

        services.unbound = {
            enable = true;
            
            settings = {
                server = {
                    # Listen only on localhost for Pi-hole to use
                    interface = [ "127.0.0.1" "::1" ];
                    port = 5335;
                    
                    # Access control
                    access-control = [
                        "127.0.0.0/8 allow"
                        "::1/128 allow"
                    ];
                    
                    # Performance tuning
                    num-threads = 4;
                    msg-cache-slabs = 8;
                    rrset-cache-slabs = 8;
                    infra-cache-slabs = 8;
                    key-cache-slabs = 8;
                    
                    # Memory cache sizes
                    rrset-cache-size = "256m";
                    msg-cache-size = "128m";
                    
                    # Prefetching
                    prefetch = true;
                    prefetch-key = true;
                    
                    # Privacy and security
                    hide-identity = true;
                    hide-version = true;
                    qname-minimisation = true;
                    
                    # DNSSEC validation
                    auto-trust-anchor-file = "/var/lib/unbound/root.key";
                    
                    # TLS certificate bundle for upstream DoT
                    tls-cert-bundle = "/etc/ssl/certs/ca-certificates.crt";
                    
                    # Logging
                    verbosity = 1;
                    log-queries = false;
                    
                    # Performance settings
                    so-rcvbuf = "4m";
                    so-sndbuf = "4m";
                    
                    # Include local domain configuration generated from secret
                    include = "/var/lib/unbound/local-domain.conf";
                };
                
                remote-control = {
                    control-enable = true;
                    control-interface = "127.0.0.1";
                };
                
                forward-zone =
                    # TMDB domains always forwarded to Quad9 (bypass country-level DNS censorship)
                    [
                        {
                            name = "themoviedb.org";
                            forward-tls-upstream = true;
                            forward-addr = [ "9.9.9.9@853#dns.quad9.net" "149.112.112.112@853#dns.quad9.net" ];
                        }
                        {
                            name = "tmdb.org";
                            forward-tls-upstream = true;
                            forward-addr = [ "9.9.9.9@853#dns.quad9.net" "149.112.112.112@853#dns.quad9.net" ];
                        }
                        {
                            name = "image.tmdb.org";
                            forward-tls-upstream = true;
                            forward-addr = [ "9.9.9.9@853#dns.quad9.net" "149.112.112.112@853#dns.quad9.net" ];
                        }
                    ]
                    # Optionally forward all other queries to upstream DoT servers
                    ++ optional cfg.unbound.forwardUpstream {
                        name = ".";
                        forward-tls-upstream = cfg.unbound.forwardTlsUpstream;
                        forward-addr = cfg.unbound.upstreamServers;
                    };
            };
        };
        
        systemd.services.unbound = {
            after = [ "network-online.target" ];
            wants = [ "network-online.target" ];
            preStart = mkAfter (
                if cfg.localZones != { } then
                    ''
                        ${pkgs.coreutils}/bin/cat > /var/lib/unbound/local-domain.conf <<EOF
                            server:
                        EOF
                        ${pkgs.coreutils}/bin/chown unbound:unbound /var/lib/unbound/local-domain.conf
                        ${pkgs.coreutils}/bin/chmod 644 /var/lib/unbound/local-domain.conf
                    ''
                else
                    ''
                        DOMAIN=$(${pkgs.coreutils}/bin/cat ${config.sops.secrets.domain.path})
                        ${if config.metadata.selfhost.mainIpv4 != null then ''
                        LOCAL_IP="${config.metadata.selfhost.mainIpv4}"
                        '' else ''
                        LOCAL_IP=$(${pkgs.iproute2}/bin/ip route get 1 | ${pkgs.gawk}/bin/awk '{print $7; exit}')
                        ''}
                        ${pkgs.coreutils}/bin/cat > /var/lib/unbound/local-domain.conf <<EOF
                            server:
                                local-zone: "local.$DOMAIN." redirect
                                local-data: "local.$DOMAIN. 3600 IN A $LOCAL_IP"
                        EOF
                        ${pkgs.coreutils}/bin/chown unbound:unbound /var/lib/unbound/local-domain.conf
                        ${pkgs.coreutils}/bin/chmod 644 /var/lib/unbound/local-domain.conf
                    ''
            );
        };

        # Pi-hole FTL DNS service
        services.pihole-ftl = {
            enable = true;
            openFirewallDNS = cfg.pihole.firewall.dns;
            openFirewallDHCP = cfg.pihole.firewall.dhcp;
            openFirewallWebserver = cfg.pihole.firewall.webserver;
            lists = cfg.pihole.lists;
            
            settings = {
                dns = {
                    # Use Unbound as upstream DNS
                    upstreams = [ "127.0.0.1#5335" ];
                    dnssec = true;
                };
                misc = {
                    # Enable for extra hosts
                    etc_dnsmasq_d = true;
                } // optionalAttrs (cfg.localZones != { }) {
                    dnsmasq_lines = [
                        "conf-file=${localZonesFile}"
                    ];
                };
            };
            privacyLevel = 0;
        };

        # "+" runs as root despite User=pihole; needed to read the domain sops secret
        # (owner unbound) and write /var/lib/pihole/local-zones.conf.
        systemd.services.pihole-ftl = mkMerge [
            (mkIf config.homelab.glance.enable {
                serviceConfig.EnvironmentFile = config.sops.secrets.pihole_env.path;
            })
            (mkIf (cfg.localZones != { }) {
                serviceConfig.ExecStartPre = mkBefore [
                "+${pkgs.writeShellScript "pihole-ftl-local-zones" ''
                    set -euo pipefail
                    DOMAIN=$(${pkgs.coreutils}/bin/cat ${config.sops.secrets.domain.path})
                    HOSTS=${config.sops.secrets.hosts.path}
                    lookup_host() {
                        ${pkgs.gawk}/bin/awk -v name="$1" '$2 == name { print $1; exit }' "$HOSTS"
                    }
                    ${pkgs.coreutils}/bin/mkdir -p /var/lib/pihole
                    {
                        ${concatMapStringsSep "\n" (
                            zone:
                            let
                                host = cfg.localZones.${zone};
                            in
                            ''
                                ip=$(lookup_host ${host})
                                if [ -n "$ip" ]; then
                                    echo "address=/${zone}.''${DOMAIN}/$ip"
                                fi
                            ''
                        ) sortedLocalZones}
                    } > ${localZonesFile}
                ''}"
            ];
            })
        ];

        # macvendor.db and gravity lists stall on this ISP without a proxy.
        # Gravity migrations still read /etc/.pihole; the SQL lives in the nix store.
        systemd.services.pihole-ftl-setup = {
                serviceConfig = {
                    BindReadOnlyPaths = [
                        "${config.services.pihole-ftl.piholePackage}/share/pihole:/etc/.pihole"
                    ];
                    # nixpkgs addList treats "already present" as failure (exit 1).
                    SuccessExitStatus = [ 1 ];
                    TimeoutStartSec = "10min";
                };
        } // optionalAttrs (cfg.pihole.socksProxy != null) {
            after = [ "sing-box.service" ];
            wants = [ "sing-box.service" ];
            environment = {
                ALL_PROXY = cfg.pihole.socksProxy;
                HTTP_PROXY = cfg.pihole.socksProxy;
                HTTPS_PROXY = cfg.pihole.socksProxy;
                all_proxy = cfg.pihole.socksProxy;
                http_proxy = cfg.pihole.socksProxy;
                https_proxy = cfg.pihole.socksProxy;
                NO_PROXY = "127.0.0.1,localhost,::1";
                no_proxy = "127.0.0.1,localhost,::1";
            };
        };

        services.pihole-web = {
            enable = true;
            ports = [ cfg.pihole.webPort ];
        };

        # Disable systemd-resolved to avoid port conflicts
        services.resolved.enable = mkForce false;
        
        # Register with Traefik if enabled
        homelab.traefik.routes = mkIf config.homelab.traefik.enable [
            {
                name = "pihole";
                subdomain = cfg.pihole.subdomain;
                backendUrl = "http://127.0.0.1:${cfg.pihole.webPort}";
            }
        ];

        # Register with Glance dashboard
        homelab.glance.services = mkIf config.homelab.glance.enable [
            {
                title = "Pihole";
                subdomain = cfg.pihole.subdomain;
                icon = "si:pihole";
                group = "Services";
            }
        ];
    };
}

