{
    imports = [
        ../../../nixos-modules/selfhost/default.nix
    ];

    config.selfhost.inference.llama-cpp = {
        dictation.enable = true;
        glimmer.enable = true;
        glimmer.uncensoredLora = true;
    };
}
