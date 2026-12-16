{ pkgs, lib, config, inputs, ... }:

with lib;
let
    cfg = config.modules.other.kicad;
    kicadColorSchemes = pkgs.fetchFromGitHub {
        owner = "pointhi";
        repo = "kicad-color-schemes";
        rev = "68ea0402f334bdbae175f6ca924743640c07183d";
        sha256 = "sha256-PYgFOyK5MyDE1vTkz5jGnPWAz0pwo6Khu91ANgJ2OO4=";
    };
    kicadTheme = "nord";
    kicadConfigVersion = versions.majorMinor pkgs.kicad-small.version;
in {
    options.modules.other.kicad = { enable = mkEnableOption "kicad"; };
    config = mkIf cfg.enable {
        home.packages = with pkgs; [
            kicad-small
        ];
        xdg.configFile."kicad/${kicadConfigVersion}/colors" = {
            source = "${kicadColorSchemes}/${kicadTheme}";
            recursive = true;
        };
    };
}
