{ config, inputs, lib, pkgs, ... }:

with lib;
let
    cfg = config.modules.agents.claude-code;
    json = pkgs.formats.json { };
    configDir = "${config.home.homeDirectory}/.claude";

    claudePackage = inputs.claude-code-nix.packages.${pkgs.stdenv.hostPlatform.system}.claude-code;
    # Prefixing PATH in a wrapper scopes extraPath tools to Claude Code (and its shells), not the login shell.
    wrappedClaude = if cfg.extraPath == [ ] then claudePackage else pkgs.symlinkJoin {
        name = "claude-code-${claudePackage.version or "wrapped"}";
        paths = [ claudePackage ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = "wrapProgram $out/bin/claude --prefix PATH : ${makeBinPath cfg.extraPath}";
    };

    tmuxNotify = pkgs.writeShellApplication {
        name = "claude-tmux-notify";
        runtimeInputs = with pkgs; [ tmux jq coreutils gawk gnugrep ];
        text = builtins.readFile ./scripts/claude-tmux-notify.sh;
    };
    notifyHook = [ { hooks = [ { type = "command"; command = "${tmuxNotify}/bin/claude-tmux-notify"; timeout = 5; } ]; } ];

    settingsFile = json.generate "claude-settings.json" cfg.settings;
    keybindingsFile = json.generate "claude-keybindings.json" ({
        "$schema" = "https://www.schemastore.org/claude-code-keybindings.json";
        "$docs" = "https://code.claude.com/docs/en/keybindings";
    } // cfg.keybindings);

    # Copy, do not symlink: Claude Code and /config write these files, then the next rebuild resets them to this baseline.
    copyBaseline = src: name: ''
        if [ -L "${configDir}/${name}" ]; then
            $DRY_RUN_CMD rm -f "${configDir}/${name}"
        fi
        $DRY_RUN_CMD install -m 0644 ${src} "${configDir}/${name}"
    '';
in {
    options.modules.agents.claude-code = {
        enable = mkEnableOption "Claude Code";
        settings = mkOption {
            type = json.type;
            default = { };
            description = "Baseline user settings (copied to ~/.claude/settings.json on activation)";
        };
        keybindings = mkOption {
            type = json.type;
            default = { };
            description = "Baseline keybindings (copied to ~/.claude/keybindings.json on activation)";
        };
        extraPath = mkOption {
            type = types.listOf types.package;
            default = [ ];
            description = "Packages put first on PATH for Claude Code only";
        };
    };

    config = mkIf cfg.enable {
        home.packages = [
            wrappedClaude
            tmuxNotify
        ];

        modules.agents.claude-code = {
            settings.theme = mkDefault "dark-ansi";
            settings.modelSettings.claude-opus-5-5.effortLevel = mkDefault "medium";
            settings.hooks.Stop = mkDefault notifyHook;
            settings.hooks.Notification = mkDefault notifyHook;
            keybindings.bindings = mkDefault [
                {
                    context = "Chat";
                    bindings = {
                        "ctrl+p" = "chat:modelPicker";
                        "alt+p" = "chat:cycleMode";
                        "shift+tab" = "command:effort";
                    };
                }
            ];
        };

        home.activation.claudeCodeBaseline = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
            mkdir -p "${configDir}"
            ${optionalString (cfg.settings != { }) (copyBaseline settingsFile "settings.json")}
            ${optionalString (cfg.keybindings != { }) (copyBaseline keybindingsFile "keybindings.json")}
        '';
    };
}
