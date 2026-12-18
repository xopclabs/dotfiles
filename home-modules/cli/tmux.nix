{ pkgs, lib, config, inputs, ... }:

with lib;
let
    cfg = config.modules.cli.tmux;
    theme = with config.colorScheme.palette; ''
        # --> Catppuccin (Dynamic)
        thm_bg=\"#${strings.toLower base00}\"
        thm_fg=\"#${strings.toLower base05}\"
        thm_cyan=\"#${strings.toLower base0C}\"
        thm_black=\"#${strings.toLower base01}\"
        thm_gray=\"#${strings.toLower base01}\"
        thm_magenta=\"#${strings.toLower base0E}\"
        thm_pink=\"#${strings.toLower base0E}\"
        thm_red=\"#${strings.toLower base08}\"
        thm_green=\"#${strings.toLower base0B}\"
        thm_yellow=\"#${strings.toLower base09}\"
        thm_blue=\"#${strings.toLower base0D}\"
        thm_orange=\"#${strings.toLower base0A}\"
        thm_black4=\"#${strings.toLower base00}\"
    '';
    catppuccin-tmux = pkgs.tmuxPlugins.mkTmuxPlugin {
        pluginName = "catppuccin";
        version = "20240118";
        src = pkgs.fetchFromGitHub {
            owner = "catppuccin";
            repo = "tmux";
            rev = "2ff900dc7a1579085cc2362fe459a1ecff78eec4";
            sha256 = "sha256-78TRFzWUKLR4QuZeiXTa4SzWHxprWav93G21uUKzBfA=";
        };
        postInstall = ''
            echo "${theme}" > $target/catppuccin-dynamic.tmuxtheme
        '';
    };
    tmux-clean-empty = pkgs.writeShellScriptBin "tmux-clean-empty" ''
        export PATH=${lib.makeBinPath [ pkgs.tmux pkgs.procps pkgs.gnused pkgs.gnugrep ]}:$PATH
        ${builtins.readFile ./scripts/tmux-clean-empty.sh}
    '';
    tmux-agent-sudo = pkgs.writeShellScriptBin "tmux-agent-sudo" ''
        export PATH=${lib.makeBinPath [ pkgs.tmux pkgs.coreutils ]}:$PATH
        export TMUX_AGENT_SUDO_RED='#${strings.toLower config.colorScheme.palette.base08}'
        export TMUX_AGENT_SUDO_BLUE='#${strings.toLower config.colorScheme.palette.base0D}'
        export TMUX_AGENT_SUDO_YELLOW='#${strings.toLower config.colorScheme.palette.base09}'
        export TMUX_AGENT_SUDO_SHELL='${pkgs.zsh}/bin/zsh'
        ${builtins.readFile ./scripts/tmux-agent-sudo.sh}
    '';
in {
    options.modules.cli.tmux = { 
        enable = mkEnableOption "tmux";
        statusPosition = mkOption {
            type = types.enum [ "top" "bottom" ];
            default = "top";
            description = "Position of the status bar";
        };
        prefixKey = mkOption {
            type = types.str;
            default = "C-t";
            description = "Prefix key combination for tmux";
        };
        mouse.enable = mkEnableOption "tmux mouse";
    };
    config = mkIf cfg.enable {
        home.packages = with pkgs; [
            tmux
            tmuxinator
            tmux-clean-empty
            tmux-agent-sudo
        ];

        programs.tmux = {
            enable = true;
            tmuxinator.enable = true;
            plugins = with pkgs.tmuxPlugins; [
                yank
                {
                    plugin = vim-tmux-navigator;
                    extraConfig = ''
                        bind-key -n C-l if-shell "$is_vim" "send-keys C-l"  "send-keys C-l"
                    '';
                }
                {
                    plugin = inputs.tmux-sessionx.packages.${pkgs.stdenv.hostPlatform.system}.default;
                    extraConfig = ''
                        set -g @sessionx-zoxide-mode 'on'
                        set -g @sessionx-bind 'l'
                        set -g @sessionx-window-height '85%'
                        set -g @sessionx-window-width '75%'
                        set -g @sessionx-preview-location 'right'
                        set -g @sessionx-preview-ratio '55%'
                        set -g @sessionx-filter-current 'false'

                        set -g @sessionx-filtered-sessions '~'

                        set -g @sessionx-bind-tree-mode 'ctrl-w'
                        set -g @sessionx-bind-new-window 'ctrl-c'
                        set -g @sessionx-bind-kill-session 'ctrl-d'
                    '';
                }
                {
                    plugin = catppuccin-tmux;
                    extraConfig = with config.colorScheme.palette; ''
                        set -g @catppuccin_flavour 'dynamic'
                        set -g @catppuccin_window_left_separator " █"
                        set -g @catppuccin_window_right_separator "█ "
                        set -g @catppuccin_window_middle_separator "█"
                        set -g @catppuccin_window_number_position "right"
                        set -g @catppuccin_window_default_fill "number"
                        set -g @catppuccin_window_default_text "#W "
                        set -g @catppuccin_window_current_fill "number"
                        set -g @catppuccin_window_current_background "#${strings.toLower base03}"
                        set -g @catppuccin_status_modules_right "date_time"
                        set -g @catppuccin_status_modules_left "session"
                        set -g @catppuccin_session_text "#{?session_group,#{session_group},#S}"
                        set -g @catppuccin_status_left_separator  "█"
                        set -g @catppuccin_status_right_separator "█"
                        set -g @catppuccin_status_right_separator_inverse "no"
                        set -g @catppuccin_status_fill "icon"
                        set -g @catppuccin_status_connect_separator "no"
                        set -g @catppuccin_window_current_text "#W #{?window_zoomed_flag,(),}"
                        set -g @catppuccin_directory_text "#{b:pane_current_path}"
                        set -g @catppuccin_date_time_text "%H:%M"
                    '';
                }
            ];

            prefix = cfg.prefixKey;
            escapeTime = 0;
            customPaneNavigationAndResize = true;
            disableConfirmationPrompt = true;
            keyMode = "vi";
            mouse = cfg.mouse.enable;
            clock24 = true;
            shell = "${pkgs.zsh}/bin/zsh";
            terminal = "screen-256color";
            extraConfig = with config.colorScheme.palette; ''
                set-option -sa terminal-overrides ",xterm*:Tc"
                set-option -ga terminal-overrides ",*-256color:Tc"

                # Extended keys and terminal notifications for pi agent
                set -g extended-keys on
                set -g extended-keys-format csi-u
                set -g allow-passthrough all
                set -g bell-action any
                set -g visual-bell off
                setw -g monitor-bell on

                # Focus tracking lets the Claude Code notify hook skip the pane you are looking at
                set -g focus-events on
                set -as terminal-features 'xterm*:extkeys'

                # Let apps in panes (Claude Code's copy, a remote tmux over ssh) set the outer terminal's clipboard via OSC 52
                set -g set-clipboard on

                # Layout
                set -g status-position ${cfg.statusPosition}
                set -g renumber-windows on
                set -g history-limit 100000

                # Panes
                bind n select-pane -L
                bind e select-pane -D 
                bind i select-pane -U
                bind o select-pane -R
                bind d kill-pane
                bind q detach-client
                bind b new-window
                bind a run-shell -b '${tmux-agent-sudo}/bin/tmux-agent-sudo'

                # Shift arrow to switch windows
                bind -n S-Left  previous-window
                bind -n S-Right next-window
                bind v copy-mode
                bind-key -T copy-mode-vi v send-keys -X begin-selection
                bind-key -T copy-mode-vi C-v send-keys -X rectangle-toggle
                bind-key -T copy-mode-vi y send-keys -X copy-selection-and-cancel
                bind-key -n C-l if-shell "$is_vim" "send-keys C-l"  "send-keys C-l"
                bind h split-window -v -c "#{pane_current_path}"
                bind s split-window -h -c "#{pane_current_path}"

                # Environment
                set-option -ga update-environment " NIRI_SOCKET HYPRLAND_INSTANCE_SIGNATURE SWAYSOCK I3SOCK WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS"

                # Auto-close untouched ordinary sessions, or managed linked sessions
                # and their newly-created windows.
                set-hook -g client-detached 'run-shell "${tmux-clean-empty}/bin/tmux-clean-empty \"#{session_name}\" \"#{@niri_managed}\" \"#{@niri_window}\""'
            '';
        };

        programs.zsh.shellAliases = {
            ssh = "ssh-tmux";
        };
    };
}
