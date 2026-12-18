{ config, inputs, lib, pkgs, ... }:

{
    options.modules.agents.claude-code.enable = lib.mkEnableOption "Claude Code";

    config = lib.mkIf config.modules.agents.claude-code.enable {
        home.packages = [
            inputs.claude-code-nix.packages.${pkgs.stdenv.hostPlatform.system}.claude-code
        ];
    };
}
