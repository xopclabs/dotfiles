{
    description = "Homelab NixOS configuration";

    inputs = {
        dotfiles.url = "path:../..";

        flight-logger.url = "path:/home/homelab/flight-logger";
        flight-logger.inputs.nixpkgs.follows = "dotfiles/nixpkgs";
    };

    outputs = { dotfiles, flight-logger, ... }: {
        nixosConfigurations.homelab = dotfiles.nixosConfigurations.homelab.extendModules {
            modules = [
                flight-logger.nixosModules.default
            ];
        };
    };
}
