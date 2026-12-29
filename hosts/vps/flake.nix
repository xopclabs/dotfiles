{
    description = "VPS NixOS configuration";

    inputs = {
        dotfiles.url = "path:../..";

        tinyfax.url = "path:/home/vps/tinyfax";
        tinyfax.inputs.nixpkgs.follows = "dotfiles/nixpkgs";

        wallpaper-generator.url = "path:/home/vps/wallpaper-generator";
        wallpaper-generator.inputs.nixpkgs.follows = "dotfiles/nixpkgs";
    };

    outputs = { dotfiles, tinyfax, wallpaper-generator, ... }: {
        nixosConfigurations.vps = dotfiles.nixosConfigurations.vps.extendModules {
            modules = [
                wallpaper-generator.nixosModules.default
                tinyfax.nixosModules.default
            ];
        };
    };
}
