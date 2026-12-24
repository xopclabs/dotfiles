{ config, lib, pkgs, llmGpuEnv, osConfig ? {}, ... }:

let
    cfg = config.modules.llm.voxtype;
    server = cfg.postProcessServer;
    useLLM = server != null;
    endpoint = if useLLM then osConfig.selfhost.inference.llama-cpp.${server} or null else null;
    python = pkgs.python3.withPackages (ps: [ ps.pyyaml ]);
    model = pkgs.fetchurl {
        url = "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin";
        hash = "sha256-H8cPd0046xaZk6w5Huo1fvR8iHV+9y7llDh5t+jivGk=";
    };
in {
    options.modules.llm.voxtype = {
        enable = lib.mkEnableOption "local push-to-talk dictation";
        duckMedia = lib.mkEnableOption "lowering media playback volume during recording";
        postProcessServer = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Name of the local llama.cpp server for transcript cleanup.";
        };
    };

    config = lib.mkIf cfg.enable {
        assertions = [{
            assertion = !useLLM || (endpoint.enable or false);
            message = "VoxType postProcessServer must name an enabled NixOS llama.cpp server.";
        }];
        sops.secrets."voxtype/cleanup.yaml" = lib.mkIf useLLM {
            sopsFile = ../../../secrets/shared/voxtype.yaml;
            key = "";
        };
        services.voxtype = {
            enable = true;
            package = if useLLM then pkgs.voxtype-vulkan.overrideAttrs (old: {
                patches = (old.patches or []) ++ [ ./collect-audio.patch ];
            }) else pkgs.voxtype-vulkan;
            environment = llmGpuEnv // lib.optionalAttrs (useLLM || cfg.duckMedia) {
                PATH = lib.makeBinPath (
                    lib.optionals useLLM [ pkgs.bash pkgs.coreutils pkgs.which ]
                    ++ lib.optional cfg.duckMedia pkgs.pulseaudio
                );
            } // lib.optionalAttrs useLLM {
                VOXTYPE_COLLECT_AUDIO = "1";
            } // lib.optionalAttrs (config.metadata.hostName == "pc") {
                PIPEWIRE_NODE = "alsa_input.pci-0000_c8_00.6.analog-stereo";
                PIPEWIRE_ALSA = ''"node.dont-fallback=true node.dont-move=true"'';
            };
            settings = {
                hotkey = {
                    enabled = true;
                    mode = "push_to_talk";
                    key = "F22";
                    cancel_key = "ESC";
                };
                audio = {
                    max_duration_secs = 180;
                } // lib.optionalAttrs cfg.duckMedia {
                    duck_media = true;
                    duck_media_volume_percent = 10;
                };
                text.filter_filler_words = lib.mkIf useLLM false;
                whisper = {
                    model = "${model}";
                    language = [ "en" "ru" "es" ];
                    on_demand_loading = false;
                    eager_processing = false;
                };
                output = {
                    mode = "type";
                    post_process = lib.mkIf useLLM {
                        command = lib.escapeShellArgs [
                            "${python}/bin/python3"
                            "${./cleanup.py}"
                            server
                            (toString (endpoint.port or 0))
                            config.sops.secrets."voxtype/cleanup.yaml".path
                        ];
                        timeout_ms = 15000;
                        fallback_on_empty = true;
                    };
                    driver_order = [ "wtype" "clipboard" ];
                    fallback_to_clipboard = true;
                    notification = {
                        on_recording_start = true;
                        on_transcription = false;
                        urgency = "low";
                    };
                };
            };
        };
    };
}
