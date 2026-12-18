{ config, lib, inputs, ...}:

{
    imports = [ 
        ../../home-modules
        ./home.nix
        ./sops.nix
        inputs.nix-colors.homeManagerModules.default
        inputs.nixvim.homeModules.nixvim
    ];
    config.modules = {
        theming.stylix.enable = true;

        cli = {
            zsh = {
                enable = true;
                envFile.enable = true;
            };
            tmux = {
                enable = true;
                statusPosition = "bottom";
                prefixKey = "C-Space";
            };
            starship = {
                enable = true;
                aws.enable = true;
                userBlockColor = "purple";
            };
            eza.enable = true;
            zoxide.enable = true;
            bat.enable = true;
            fzf.enable = true;

            git.enable = true;
            awscli.enable = true;
            btop.enable = true;
            nh.enable = true;
            tldr.enable = true;
            scripts.enable = true;
        };

        fileManagers.yazi.enable = true;

        desktop.other.xdg.enable = true;

        packages.common.enable = true;

        agents.claude-code = {
            enable = true;
            clipboard.client.enable = true;
        };
    };
    config.colorScheme = inputs.nix-colors.colorSchemes.nord;
}
