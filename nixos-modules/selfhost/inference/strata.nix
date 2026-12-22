{ config, lib, ... }:

let
    cfg = config.homelab.inference.strata;
    family = "qwen4-35b-a3b";
    quant = "UD-IQ4_XS";
    container = config.virtualisation.oci-containers.containers.strata;
    modelDir = "${cfg.dataDir}/models/Qwen4-35B-A3B-${quant}";
in {
    options.homelab.inference.strata = {
        enable = lib.mkEnableOption "Strata inference for Qwen4 on the NVIDIA GPU";
        subdomain = lib.mkOption {
            type = lib.types.strMatching ".*\\.local";
            description = "Internal Traefik subdomain for Strata.";
        };
        port = lib.mkOption {
            type = lib.types.port;
            default = 18082;
            description = "Loopback port for Strata.";
        };
        dataDir = lib.mkOption {
            type = lib.types.path;
            default = "/srv/strata";
            description = "Persistent directory for Strata state and local model weights.";
        };
    };

    config = lib.mkIf cfg.enable {
        sops.secrets."strata/api-key" = {
            sopsFile = ../../../secrets/hosts/homelab.yaml;
            restartUnits = [ "${container.serviceName}.service" ];
        };

        systemd.tmpfiles.rules = [
            "d ${cfg.dataDir} 0700 root root -"
            "d ${cfg.dataDir}/state 0700 root root -"
            "d ${modelDir} 0700 root root -"
        ];

        virtualisation.oci-containers.containers.strata = {
            image = "ghcr.io/niko1221/strata:0.2.37-cuda13";
            pull = "missing";
            ports = [ "127.0.0.1:${toString cfg.port}:8080" ];
            volumes = [
                "${cfg.dataDir}/state:/data"
                "${modelDir}:/models:ro"
                "${config.sops.secrets."strata/api-key".path}:/run/secrets/strata-api-key:ro"
            ];
            environment = {
                API_KEY_FILE = "/run/secrets/strata-api-key";
                MODEL_PATH = "/models";
                FAMILY = family;
                MODEL = quant;
                CONTEXT = "512k";
                PARALLEL = "1";
                VISION = "off";
                DRAFTING = "off";
                KV = "int8";
                LOOP = "off";
                STRATA_RAM_KEEP_GIB = "8";
                STRATA_SET = "vram-reserve-mib=1536 ple-io=mmap conversation-cache-mib=1024 pool-workers=4 idle-unload=600";
            };
            extraOptions = [
                "--device=nvidia.com/gpu=0"
                "--security-opt=no-new-privileges"
                "--stop-timeout=120"
                "--shm-size=2g"
                "--ulimit=memlock=-1:-1"
            ];
        };

        systemd.services.${container.serviceName} = {
            after = [ "systemd-tmpfiles-setup.service" ];
            unitConfig.ConditionPathExists = map (shard:
                "${modelDir}/Qwen4-35B-A3B-${quant}-${shard}-of-00002.gguf"
            ) [ "00001" "00002" ];
            serviceConfig.TimeoutStopSec = lib.mkForce 150;
        };

        homelab.traefik.routes = lib.mkIf config.homelab.traefik.enable [
            {
                name = "inference";
                inherit (cfg) subdomain;
                backendUrl = "http://127.0.0.1:${toString cfg.port}";
                pathPrefix = "/v1/";
            }
        ];
    };
}
