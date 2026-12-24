{ config, lib, pkgs, ... }:

let
    cfg = config.selfhost.inference.llama-cpp;
    package = pkgs.callPackage ./derivation.nix {};
    gpuEnv = gpu: {
        DRI_PRIME = "pci-${lib.replaceStrings [ ":" "." ] [ "_" "_" ] gpu.pciAddress}!";
    };
    portOption = default: lib.mkOption {
        type = lib.types.port;
        inherit default;
        description = "Loopback HTTP port.";
    };
    mkServer = name: { port, gpu, model, settings }: {
        description = "llama.cpp inference server (${name})";
        wantedBy = [ "multi-user.target" ];
        environment = gpuEnv gpu;
        serviceConfig = {
            ExecStart = lib.escapeShellArgs ([
                (lib.getExe' package "llama-server")
                "--host" "127.0.0.1"
                "--port" (toString port)
                "--model" (toString model)
                "--alias" name
            ] ++ lib.cli.toCommandLine (option: {
                option = "--${option}";
                sep = null;
                explicitBool = false;
            }) settings);
            Restart = "on-failure";
            RestartSec = 5;
            DynamicUser = true;
            SupplementaryGroups = [ "render" ];
            NoNewPrivileges = true;
            PrivateTmp = true;
            ProtectHome = true;
            ProtectSystem = "strict";
        };
    };
in {
    options.selfhost.inference.llama-cpp = {
        dictation = {
            enable = lib.mkEnableOption "llama.cpp transcript cleanup on the integrated GPU";
            port = portOption 8081;
        };
        glimmer = {
            enable = lib.mkEnableOption "Muse Glimmer INT4 inference on the discrete GPU";
            port = portOption 8082;
            contextSize = lib.mkOption {
                type = lib.types.ints.positive;
                default = 131072;
                description = "Maximum context size in tokens.";
            };
        };
    };

    config = {
        assertions = [{
            assertion = !(cfg.dictation.enable && cfg.glimmer.enable) || cfg.dictation.port != cfg.glimmer.port;
            message = "The dictation and Glimmer servers need distinct ports.";
        }];

        systemd.services.llama-cpp-dictation = lib.mkIf cfg.dictation.enable (mkServer "dictation" {
            inherit (cfg.dictation) port;
            gpu = config.metadata.hardware.igpu;
            model = pkgs.fetchurl {
                url = "https://huggingface.co/Qwen/Qwen3-1.7B-GGUF/resolve/90862c4b9d2787eaed51d12237eafdfe7c5f6077/Qwen3-1.7B-Q8_0.gguf";
                hash = "sha256-BhtU2q3gdrXTNi2sJSZ40X2oxo8HVgvnCBjKzmWQyxo=";
            };
            settings = {
                ctx-size = 8192;
                gpu-layers = 99;
                parallel = 1;
                jinja = true;
                reasoning = "off";
            };
        });

        systemd.services.llama-cpp-glimmer = lib.mkIf cfg.glimmer.enable (mkServer "glimmer" {
            inherit (cfg.glimmer) port;
            gpu = config.metadata.hardware.gpu;
            model = pkgs.fetchurl {
                url = "https://huggingface.co/meta-models/Muse-Glimmer-1.5-30B-GGUF/resolve/916bf4e6737f6e99751310a7d4c569f21da516aa/Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf";
                hash = "sha256-3tILO7Ppi5hypT5uTFm0suTHfXk8lVmsXFNNQVrd65E=";
            };
            settings = {
                device = "Vulkan0";
                ctx-size = cfg.glimmer.contextSize;
                gpu-layers = 53;
                fit = "off";
                batch-size = 2048;
                ubatch-size = 128;
                parallel = 1;
                cache-ram = 0;
                no-context-shift = true;
                cache-type-k = "q4_0";
                cache-type-v = "q4_0";
                flash-attn = "on";
                jinja = true;
                reasoning-effort = "high";
            };
        });
    };
}
