{ config, lib, pkgs, ... }:

with lib;
let
    cfg = config.modules.agents.claude-code.clipboard;

    serve = pkgs.writeShellApplication {
        name = "claude-clip-serve";
        runtimeInputs = with pkgs; [ wl-clipboard coreutils gnugrep ];
        text = builtins.readFile ./scripts/clip-serve.sh;
    };

    shim = tool: pkgs.writeShellApplication {
        name = tool;
        runtimeInputs = with pkgs; [ socat coreutils ];
        text = "tool='${tool}'\n" + builtins.readFile ./scripts/clip-shim.sh;
    };
    shims = pkgs.symlinkJoin {
        name = "claude-clip-shims";
        paths = [ (shim "xclip") (shim "wl-paste") ];
    };
in {
    options.modules.agents.claude-code.clipboard = {
        server.enable = mkEnableOption "serving clipboard images to remote Claude Code over an SSH-forwarded socket";
        client.enable = mkEnableOption "Ctrl+V in Claude Code reading images from the desktop over an SSH-forwarded socket";
    };

    config = mkMerge [
        (mkIf cfg.server.enable {
            # Forward it with: RemoteForward /tmp/claude-clip-%r.sock ${XDG_RUNTIME_DIR}/claude-clip.sock
            systemd.user.sockets.claude-clip = {
                Unit.Description = "Clipboard images for remote Claude Code";
                Socket = {
                    ListenStream = "%t/claude-clip.sock";
                    Accept = true;
                    SocketMode = "0600";
                };
                Install.WantedBy = [ "sockets.target" ];
            };
            systemd.user.services."claude-clip@" = {
                Unit.Description = "Serve one clipboard image request";
                Service = {
                    ExecStart = "${serve}/bin/claude-clip-serve";
                    StandardInput = "socket";
                    StandardOutput = "socket";
                    StandardError = "journal";
                };
            };
        })
        (mkIf cfg.client.enable {
            modules.agents.claude-code.extraPath = [ shims ];
        })
    ];
}
