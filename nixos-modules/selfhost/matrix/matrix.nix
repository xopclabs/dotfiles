{ config, lib, pkgs, ... }:

with lib;
let
    cfg = config.homelab.matrix;
    rtcJwtPath = "/livekit/jwt";
    rtcSfuPath = "/livekit/sfu";
    rtcJwtPort = 7890;
    rtcSfuPort = 7880;
    rtcTcpPort = 7881;
    rtcUdpPort = 7882;
    rtcKeyFile = "/var/lib/matrix-rtc-keys/livekit.key";
    # The pinned authorization service supports direct client requests without an appservice.
    rtcJwtUrl = "https://$MATRIX_SERVER_NAME${rtcJwtPath}";

    synapseRuntimeConfigTemplate = pkgs.writeText "synapse-runtime-config.yaml.tpl" (''
server_name: "$MATRIX_SERVER_NAME"
public_baseurl: "https://$MATRIX_ELEMENT_BASE_URL"
'' + optionalString cfg.rtc.enable ''
matrix_rtc:
  transports:
    - type: livekit
      livekit_service_url: "${rtcJwtUrl}"
extra_well_known_client_content:
  org.matrix.msc4143.rtc_foci:
    - type: livekit
      livekit_service_url: "${rtcJwtUrl}"
'' + optionalString cfg.coturn.enable ''
turn_uris:
  - "turn:$MATRIX_SERVER_NAME:${toString cfg.coturn.port}?transport=udp"
  - "turn:$MATRIX_SERVER_NAME:${toString cfg.coturn.port}?transport=tcp"
'');

    elementConfigTemplate = pkgs.writeText "element-config.json.tpl" (builtins.toJSON {
        default_server_config = {
            "m.homeserver" = {
                # Same origin as Element Web avoids browser private-network blocks on
                # cross-host requests (element.vm.local -> matrix.vm.local).
                base_url = "https://$MATRIX_ELEMENT_BASE_URL";
                server_name = "$MATRIX_SERVER_NAME";
            };
        };
        brand = "Element";
        disable_guests = true;
        disable_3pid_login = true;
        show_labs_settings = false;
    });
in
{
    imports = [
        ./ntfy-bot.nix
    ];

    options.homelab.matrix = {
        enable = mkEnableOption "Matrix Synapse homeserver with Element Web and TURN";

        subdomain = mkOption {
            type = types.str;
            description = "Subdomain for Matrix Synapse (e.g. 'matrix.vm.local')";
        };

        elementSubdomain = mkOption {
            type = types.str;
            description = "Subdomain for Element Web client (e.g. 'element.vm.local')";
        };

        synapsePort = mkOption {
            type = types.int;
            default = 8098;
            description = "Port for Synapse client API listener";
        };

        elementPort = mkOption {
            type = types.int;
            default = 8088;
            description = "Port for Element Web nginx";
        };

        enableRegistration = mkOption {
            type = types.bool;
            default = false;
            description = "Allow public registration (keep false; use registration_shared_secret to create accounts via CLI)";
        };

        maxUploadSize = mkOption {
            type = types.str;
            default = "100M";
            description = "Maximum file upload size";
        };

        rtc.enable = mkEnableOption "MatrixRTC calls via LiveKit for Element X";

        coturn = {
            enable = mkOption {
                type = types.bool;
                default = true;
                description = "Enable coturn TURN server for voice/video calls";
            };

            port = mkOption {
                type = types.int;
                default = 3478;
                description = "STUN/TURN listener port";
            };

            minRelayPort = mkOption {
                type = types.int;
                default = 49000;
                description = "Minimum port for media relay";
            };

            maxRelayPort = mkOption {
                type = types.int;
                default = 50000;
                description = "Maximum port for media relay";
            };

            openFirewall = mkOption {
                type = types.bool;
                default = true;
                description = "Open firewall ports for TURN server";
            };
        };
    };

    config = mkIf cfg.enable (mkMerge [
        {
            sops.secrets."matrix/synapse-secret" = {
                sopsFile = ../../../secrets/shared/selfhost.yaml;
                owner = "matrix-synapse";
                group = "matrix-synapse";
            };

            homelab.postgres.enable = true;

            # Synapse requires C collation; ensureDatabases uses the system default,
            # so we create the database ourselves with the correct locale.
            systemd.services.matrix-synapse-db-setup = {
                description = "Create Matrix Synapse PostgreSQL database with C collation";
                after = [ "postgresql.service" ];
                requires = [ "postgresql.service" ];
                before = [ "matrix-synapse.service" ];
                wantedBy = [ "multi-user.target" ];
                serviceConfig = {
                    Type = "oneshot";
                    RemainAfterExit = true;
                    User = "postgres";
                    ExecStart = pkgs.writeShellScript "matrix-synapse-db-setup" ''
                        set -euo pipefail
                        PSQL="${config.services.postgresql.package}/bin/psql"
                        "$PSQL" -tc "SELECT 1 FROM pg_roles WHERE rolname='matrix-synapse'" | grep -q 1 || \
                            "$PSQL" -c "CREATE USER \"matrix-synapse\""
                        "$PSQL" -tc "SELECT 1 FROM pg_database WHERE datname='matrix-synapse'" | grep -q 1 || \
                            "$PSQL" -c "CREATE DATABASE \"matrix-synapse\" ENCODING 'UTF8' LC_COLLATE='C' LC_CTYPE='C' TEMPLATE=template0 OWNER=\"matrix-synapse\""
                    '';
                };
            };
        }

        {
            services.matrix-synapse = {
                enable = true;

                settings = {
                    # Overridden at runtime via extraConfigFiles (needs $DOMAIN from sops env)
                    server_name = "localhost";

                    listeners = [
                        {
                            port = cfg.synapsePort;
                            bind_addresses = [ "127.0.0.1" ];
                            type = "http";
                            tls = false;
                            x_forwarded = true;
                            resources = [
                                {
                                    names = [ "client" "federation" ];
                                    compress = true;
                                }
                            ];
                        }
                    ];

                    database = {
                        name = "psycopg2";
                        args = {
                            host = "/run/postgresql";
                            database = "matrix-synapse";
                            user = "matrix-synapse";
                            cp_min = 5;
                            cp_max = 10;
                        };
                    };

                    enable_registration = cfg.enableRegistration;
                    enable_registration_without_verification = cfg.enableRegistration;

                    url_preview_enabled = true;
                    url_preview_ip_range_blacklist = [
                        "127.0.0.0/8" "10.0.0.0/8" "172.16.0.0/12"
                        "192.168.0.0/16" "100.64.0.0/10" "169.254.0.0/16"
                        "::1/128" "fe80::/10" "fc00::/7"
                    ];

                    trusted_key_servers = [
                        { server_name = "matrix.org"; }
                    ];
                    suppress_key_server_warning = true;

                    max_upload_size = cfg.maxUploadSize;
                    turn_user_lifetime = "1h";
                    turn_allow_guests = false;
                } // optionalAttrs cfg.rtc.enable {
                    experimental_features.msc4143_enabled = true;
                    max_event_delay_duration = "24h";
                    rc_message = { per_second = 0.5; burst_count = 30; };
                    rc_delayed_event_mgmt = { per_second = 1; burst_count = 20; };
                    serve_server_wellknown = true;
                };

                extraConfigFiles = [
                    config.sops.secrets."matrix/synapse-secret".path
                    "/run/matrix-synapse/runtime-config.yaml"
                ];
            };

            systemd.services.matrix-synapse = {
                after = [ "postgresql.service" "matrix-synapse-db-setup.service" ];
                requires = [ "postgresql.service" "matrix-synapse-db-setup.service" ];
                serviceConfig.EnvironmentFile = [ config.sops.secrets."traefik/env".path ];
                serviceConfig.ExecStartPre = mkAfter [
                    (pkgs.writeShellScript "matrix-synapse-runtime-config" ''
                        set -euo pipefail
                        export MATRIX_SERVER_NAME="${cfg.subdomain}.$DOMAIN"
                        export MATRIX_ELEMENT_BASE_URL="${cfg.elementSubdomain}.$DOMAIN"
                        ${pkgs.envsubst}/bin/envsubst -i "${synapseRuntimeConfigTemplate}" > /run/matrix-synapse/runtime-config.yaml
                    '')
                ];
            };
        }

        {
            services.nginx.virtualHosts."element-web-internal" = {
                listen = [{ addr = "127.0.0.1"; port = cfg.elementPort; }];
                root = "${pkgs.element-web}";
                locations."= /config.json".alias = "/run/element-web/config.json";
                # Element also requests config.<hostname>.json; without this, tryFiles
                # falls through to index.html and breaks startup.
                locations."~ ^/config\\..+\\.json$".alias = "/run/element-web/config.json";
                locations."/".tryFiles = "$uri $uri/ /index.html";
            };

            systemd.services.element-web-config = {
                description = "Generate Element Web configuration";
                after = [ "network.target" ];
                wantedBy = [ "multi-user.target" ];
                before = [ "nginx.service" ];
                serviceConfig = {
                    Type = "oneshot";
                    RemainAfterExit = true;
                    RuntimeDirectory = "element-web";
                    RuntimeDirectoryPreserve = "yes";
                    EnvironmentFile = config.sops.secrets."traefik/env".path;
                    ExecStart = pkgs.writeShellScript "element-web-config" ''
                        set -euo pipefail
                        export MATRIX_SERVER_NAME="${cfg.subdomain}.$DOMAIN"
                        export MATRIX_ELEMENT_BASE_URL="${cfg.elementSubdomain}.$DOMAIN"
                        ${pkgs.envsubst}/bin/envsubst -i "${elementConfigTemplate}" > /run/element-web/config.json
                    '';
                };
            };

            systemd.services.nginx = {
                after = [ "element-web-config.service" ];
                wants = [ "element-web-config.service" ];
            };
        }

        (mkIf cfg.coturn.enable {
            sops.secrets."matrix/coturn-secret" = {
                sopsFile = ../../../secrets/shared/selfhost.yaml;
            };

            users.users.turnserver = {
                isSystemUser = true;
                group = "turnserver";
            };
            users.groups.turnserver = {};

            systemd.services.coturn = {
                description = "Coturn TURN server for Matrix voice/video calls";
                after = [ "network-online.target" ];
                wants = [ "network-online.target" ];
                wantedBy = [ "multi-user.target" ];

                serviceConfig = {
                    Type = "simple";
                    User = "turnserver";
                    Group = "turnserver";
                    RuntimeDirectory = "coturn";
                    ExecStartPre = [
                        "+${pkgs.writeShellScript "coturn-generate-config" ''
                            set -euo pipefail
                            TURN_SECRET=$(cat ${config.sops.secrets."matrix/coturn-secret".path})
                            {
                                echo "listening-port=${toString cfg.coturn.port}"
                                echo "min-port=${toString cfg.coturn.minRelayPort}"
                                echo "max-port=${toString cfg.coturn.maxRelayPort}"
                                echo "use-auth-secret"
                                printf 'static-auth-secret=%s\n' "$TURN_SECRET"
                                echo "realm=turn.local"
                                echo "no-tls"
                                echo "no-dtls"
                                echo "no-cli"
                                echo "fingerprint"
                                echo "log-file=stdout"
                            } > /run/coturn/turnserver.conf
                            chown turnserver:turnserver /run/coturn/turnserver.conf
                            chmod 600 /run/coturn/turnserver.conf
                        ''}"
                    ];
                    ExecStart = "${pkgs.coturn}/bin/turnserver -c /run/coturn/turnserver.conf";
                    Restart = "on-failure";
                    RestartSec = "5s";
                    LimitNOFILE = 65536;
                };
            };

            networking.firewall = mkIf cfg.coturn.openFirewall {
                allowedTCPPorts = [ cfg.coturn.port ];
                allowedUDPPorts = [ cfg.coturn.port ];
                allowedUDPPortRanges = [
                    { from = cfg.coturn.minRelayPort; to = cfg.coturn.maxRelayPort; }
                ];
            };
        })

        (mkIf cfg.rtc.enable {
            assertions = [{
                assertion = config.homelab.traefik.enable;
                message = "MatrixRTC requires homelab.traefik for HTTPS and WebSocket routing.";
            }];

            systemd.services.matrix-rtc-keys = {
                description = "Provision the shared LiveKit API key";
                serviceConfig = {
                    Type = "oneshot";
                    RemainAfterExit = true;
                    StateDirectory = "matrix-rtc-keys";
                    StateDirectoryMode = "0700";
                    UMask = "0077";
                };
                script = ''
                    set -eu
                    if [ ! -s ${rtcKeyFile} ]; then
                        secret=$(${lib.getExe pkgs.openssl} rand -hex 32)
                        printf 'matrix-rtc: %s\n' "$secret" > ${rtcKeyFile}.tmp
                        mv -f ${rtcKeyFile}.tmp ${rtcKeyFile}
                    fi
                '';
            };

            services.livekit = {
                enable = true;
                keyFile = rtcKeyFile;
                settings = {
                    port = rtcSfuPort;
                    bind_addresses = [ "127.0.0.1" ];
                    rtc = {
                        tcp_port = rtcTcpPort;
                        udp_port = rtcUdpPort;
                        port_range_start = 0;
                        port_range_end = 0;
                    };
                    room.auto_create = false;
                };
            };

            services.lk-jwt-service = {
                enable = true;
                port = rtcJwtPort;
                keyFile = rtcKeyFile;
                livekitUrl = "wss://${cfg.subdomain}.$DOMAIN${rtcSfuPath}";
            };

            systemd.services.livekit = {
                requires = [ "matrix-rtc-keys.service" ];
                after = [ "matrix-rtc-keys.service" ];
            };

            systemd.services.lk-jwt-service = {
                requires = [ "matrix-rtc-keys.service" ];
                after = [ "matrix-rtc-keys.service" "livekit.service" ];
                wants = [ "livekit.service" ];
                environment.LIVEKIT_JWT_BIND = mkForce "127.0.0.1:${toString rtcJwtPort}";
                serviceConfig = {
                    EnvironmentFile = [ config.sops.secrets."traefik/env".path ];
                    ExecStart = mkForce (pkgs.writeShellScript "lk-jwt-service-start" ''
                        set -eu
                        export LIVEKIT_FULL_ACCESS_HOMESERVERS="${cfg.subdomain}.$DOMAIN"
                        export LIVEKIT_URL="wss://$LIVEKIT_FULL_ACCESS_HOMESERVERS${rtcSfuPath}"
                        exec ${lib.getExe config.services.lk-jwt-service.package}
                    '');
                };
            };

            networking.firewall.allowedTCPPorts = [ rtcTcpPort ];
            networking.firewall.allowedUDPPorts = [ rtcUdpPort ];

            services.traefik.dynamicConfigOptions.http.middlewares = {
                matrix-rtc-jwt-strip.stripPrefix.prefixes = [ rtcJwtPath ];
                matrix-rtc-sfu-strip.stripPrefix.prefixes = [ rtcSfuPath ];
            };

            homelab.traefik.routes = map (route: {
                subdomain = cfg.subdomain;
                middlewares = [ "default-headers" "https-redirect" "home-ipwhitelist" "${route.name}-strip" ];
                inherit (route) name pathPrefix;
                backendUrl = "http://127.0.0.1:${toString route.port}";
                priority = 100;
            }) [
                { name = "matrix-rtc-jwt"; pathPrefix = "${rtcJwtPath}/"; port = rtcJwtPort; }
                { name = "matrix-rtc-sfu"; pathPrefix = "${rtcSfuPath}/"; port = rtcSfuPort; }
            ];
        })

        (mkIf config.homelab.traefik.enable {
            homelab.traefik.routes = [
                {
                    name = "matrix-synapse";
                    subdomain = cfg.subdomain;
                    backendUrl = "http://127.0.0.1:${toString cfg.synapsePort}";
                }
                {
                    name = "element-web";
                    subdomain = cfg.elementSubdomain;
                    backendUrl = "http://127.0.0.1:${toString cfg.elementPort}";
                }
                {
                    name = "element-matrix-api";
                    subdomain = cfg.elementSubdomain;
                    backendUrl = "http://127.0.0.1:${toString cfg.synapsePort}";
                    pathPrefix = "/_matrix";
                    pathPrefixExtra = [ "/.well-known/matrix" ];
                    priority = 100;
                }
            ];
        })

        (mkIf config.homelab.glance.enable {
            homelab.glance.services = [
                {
                    title = "Element";
                    subdomain = cfg.elementSubdomain;
                    icon = "si:element";
                    group = "Services";
                }
            ];
        })
    ]);
}
