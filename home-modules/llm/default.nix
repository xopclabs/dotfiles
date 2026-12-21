{ config, lib, ... }:

let
    gpu = config.metadata.hardware.gpu.pciAddress or null;
in {
    _module.args.llmGpuEnv = lib.optionalAttrs (gpu != null) {
        DRI_PRIME = "pci-${lib.replaceStrings [ ":" "." ] [ "_" "_" ] gpu}!";
    };

    imports = [
        ./llama-cpp/llama-cpp.nix
        ./voxtype/voxtype.nix
    ];
}
