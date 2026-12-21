{ config, lib, pkgs, llmGpuEnv, ... }:

let
    cfg = config.modules.llm.llama-cpp;
    models = import ../models.nix { inherit pkgs; };
    inherit (lib) mkOption types;
    server = types.submodule ({ name, ... }: {
        options = {
            model = mkOption {
                type = types.either (types.enum (builtins.attrNames models)) types.path;
                description = "Model name from the catalog or an absolute GGUF path.";
                apply = value: if builtins.isString value then models.${value} or value else value;
            };
            port = mkOption {
                type = types.port;
                default = 8081;
            };
            contextSize = mkOption {
                type = types.ints.positive;
                default = 8192;
            };
            gpuLayers = mkOption {
                type = types.ints.unsigned;
                default = 99;
            };
            extraArgs = mkOption {
                type = types.listOf types.str;
                default = lib.optionals (name == "dictation") [ "--parallel" "1" "--jinja" "--reasoning" "off" ];
            };
            environment = mkOption {
                type = types.attrsOf types.str;
                default = {};
            };
        };
    });
    mkServer = name: s: lib.nameValuePair "llama-cpp-${name}" {
        Unit.Description = "llama.cpp inference server (${name})";
        Install.WantedBy = [ "default.target" ];
        Service = {
            ExecStart = lib.escapeShellArgs ([
                "${cfg.package}/bin/llama-server"
                "--host" "127.0.0.1"
                "--port" (toString s.port)
                "--model" (toString s.model)
                "--alias" name
                "--ctx-size" (toString s.contextSize)
                "--gpu-layers" (toString s.gpuLayers)
            ] ++ s.extraArgs);
            Environment = lib.mapAttrsToList (key: value: "${key}=${value}") (llmGpuEnv // s.environment);
            Restart = "on-failure";
            RestartSec = 5;
        };
    };
in {
    options.modules.llm.llama-cpp = {
        enable = lib.mkEnableOption "local llama.cpp inference servers";
        package = mkOption {
            type = types.package;
            default = pkgs.llama-cpp.override { vulkanSupport = true; };
        };
        servers = mkOption {
            type = types.attrsOf server;
            default = {};
        };
    };

    config = lib.mkIf cfg.enable {
        assertions = [{
            assertion = lib.allUnique (map (s: s.port) (lib.attrValues cfg.servers));
            message = "Each llama.cpp server needs a distinct port.";
        }];
        systemd.user.services = lib.mapAttrs' mkServer cfg.servers;
    };
}
