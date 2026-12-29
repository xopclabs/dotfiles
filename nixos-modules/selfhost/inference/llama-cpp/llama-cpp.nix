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
            enable = lib.mkEnableOption "llama.cpp transcript cleanup on the discrete GPU";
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
            uncensoredLora = lib.mkEnableOption
                "the AtomicChat uncensored LoRA adapter, loaded but not applied; clients opt in per request via the lora field";
        };
    };

    config = {
        assertions = [{
            assertion = !(cfg.dictation.enable && cfg.glimmer.enable) || cfg.dictation.port != cfg.glimmer.port;
            message = "The dictation and Glimmer servers need distinct ports.";
        }];

        systemd.services.llama-cpp-dictation = lib.mkIf cfg.dictation.enable (mkServer "dictation" {
            inherit (cfg.dictation) port;
            gpu = config.metadata.hardware.gpu;
            model = pkgs.fetchurl {
                url = "https://huggingface.co/Qwen/Qwen3-1.7B-GGUF/resolve/90862c4b9d2787eaed51d12237eafdfe7c5f6077/Qwen3-1.7B-Q8_0.gguf";
                hash = "sha256-BhtU2q3gdrXTNi2sJSZ40X2oxo8HVgvnCBjKzmWQyxo=";
            };
            settings = {
                ctx-size = 2048;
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
                url = "https://huggingface.co/ISTA-DASLab/Muse-Glimmer-1.5-30B-GSQ-RCO-GGUF/resolve/910b6e20c9764098ef08b708df2e2be98a3c8394/Muse-Glimmer-1.5-30B-GSQ-RCO-IQ3_XXS.gguf";
                hash = "sha256-dE17Q+eyVgR5IGcViNw+atb7I7mfXMaOUSz8hWxiB2I==";
            };
            settings = {
                threads = 12;
                mmproj = pkgs.fetchurl {
                    url = "https://huggingface.co/ISTA-DASLab/Muse-Glimmer-1.5-30B-GSQ-RCO-GGUF/resolve/910b6e20c9764098ef08b708df2e2be98a3c8394/mmproj-Muse-Glimmer-1.5-30B-Q8_0.gguf";
                    hash = "sha256-iTSGcCa8XDo0rkKi/FaxIsMMTj6MZyTD7Fq1mDcdwQc=";
                };
                device = "Vulkan0";
                ctx-size = cfg.glimmer.contextSize;
                gpu-layers = 53;
                fit = "off";
                batch-size = 2048;
                ubatch-size = 128;
                parallel = 2;
                cache-ram = 4096;
                no-context-shift = true;
                cache-type-k = "q4_0";
                cache-type-v = "q4_0";
                flash-attn = "on";
                jinja = true;
                reasoning-effort = "high";
            } // lib.optionalAttrs cfg.glimmer.uncensoredLora {
                lora = pkgs.fetchurl {
                    url = "https://huggingface.co/AtomicChat/Muse-Glimmer-1.5-30B-Uncensored-GGUF/resolve/e7a89419e5ef0e888720dd2eca9c7e76fdbfb9a2/Muse-Glimmer-1.5-30B-Uncensored-LoRA.gguf";
                    hash = "sha256-Gv55UBdAO99MRHfVVcUzTjpo2jaCBD87Ki3OLWd+9rE==";
                };
                lora-init-without-apply = true;
            };
        });
    };
}
