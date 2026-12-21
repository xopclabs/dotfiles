{ config, lib, inputs, ... }:

let
    monitors = config.metadata.hardware.monitors;
    internalMonitors = lib.filter (mon: mon.internal) (lib.attrValues monitors);
    internalMonitor = builtins.head internalMonitors;
    oledMonitor = monitors.oled;
in {
    imports = [
        ../../home-modules
        ./home.nix
        ./metadata.nix
        inputs.nix-colors.homeManagerModules.default
        inputs.nixvim.homeModules.nixvim
    ];
    
    config.modules = {
        llm = {
            llama-cpp = {
                enable = true;
                servers.dictation.model = "qwen3-1.7b-q8";
            };
            voxtype = {
                enable = true;
                duckMedia = true;
                postProcessServer = "dictation";
            };
        };

        desktop = {
            shells.noctalia = {
                enable = true;
                settings.notification = {
                    monitors = config.metadata.hardware.monitors.gem12.connectors;
                    position = "bottom_center";
                    prefer_app_monitor = lib.mkForce false;
                    scale = 1.25;
                    background_opacity = 1.0;
                };
                weather.enable = true;
            };

            wm = {
                hyprland.enable = false;
                niri = {
                    enable = true;
                    sessionRestore.enable = false;
                };
                gamma = {
                    enable = true;
                    outputs.${builtins.head internalMonitor.connectors} = {
                        contrast = 1.0;
                        brightness = 1.0;
                        gamma = 1.3;
                    };
                };
                wallpaperRotate.enable = true;
                hypridle = {
                    enable = true;
                    dpmsInternal.timeout = 15 * 60;
                    dpmsExternal.timeout = 15 * 60;
                    suspend.timeout = 60 * 60;
                    lock.enable = false;
                };
                scripts.enable = true;
            };
            widgets.eww = {
                enable = true;
                layout = "internal-monitor-dashboard";
                grid = {
                    rows = 7;
                    cols = 11;
                    unit = "77px";
                    gap = {
                        horizontal = "8px";
                        vertical = "8px";
                    };
                    margin = {
                        horizontal = "16px";
                        vertical = "20px";
                    };
                };
            };

            other = {
                xdg.enable = true;
                gtk.enable = true;
            };
        };

        theming = {
            stylix.enable = true;
        };

        cli = {
            zsh.enable = true;
            tmux = {
                enable = true;
                mouse.enable = true;
            };
            starship.enable = true;
            eza.enable = true;
            zoxide.enable = true;
            bat.enable = true;
            fzf.enable = true;

            git.enable = true;
            gpg.enable = false;
            ssh.enable = true;
            awscli.enable = true;
            udiskie.enable = true;
            btop.enable = true;
            nh.enable = true;
            tldr.enable = true;
            scripts.enable = true;
            catprint.enable = true;
        };

        terminals = {
            kitty.enable = true;
        };

        editors = {
            vscode.enable = true;
            cursor.enable = true;
            nvim.enable = true;
        };

        agents = {
            pi.enable = true;
            claude-code = {
                enable = true;
                clipboard.server.enable = true;
            };
        };

        fileManagers = {
            yazi.enable = true;
            nautilus.enable = true;
        };

        gui = {
            flameshot.enable = false;
            easyeffects.enable = false;
        };

        browsers = {
            firefox.enable = true;
            chromium.enable = true;
        };

        media = {
            ffmpeg.enable = true;
            video.mpv.enable = true;
            video.vlc.enable = true;
            audio = {
                feishin.enable = true;
                kew.enable = true;
                zap = {
                    enable = true;
                    popupOutput = "eDP-1";
                };
            };
        };

        packages = {
            common.enable = true;
            optional.enable = true;
        };

        other = {
            kicad.enable = true;
            plover.enable = false;
            minecraft.enable = true;
            mangohud.enable = true;
            phoneControl = {
                enable = true;
                notifications.enable = true;
                notifications.callHeadset = "98:8E:79:01:2A:27";
                webcam.enable = true;
                webcam.phone = "adb-4a8784fd-7wKStb";
                autoUnlock = true;
            };
            autofirma.enable = false;
        };
    };

    config.colorScheme = inputs.nix-colors.colorSchemes.nord;
}
