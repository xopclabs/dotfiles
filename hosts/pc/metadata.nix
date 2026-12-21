{ ... }:

{
    imports = [
        ../metadata.nix
    ];

    metadata = {
        user = "xopc";
        hostName = "pc";
        network.ipv4 = "192.168.1.150";

        hardware.igpu = {
            vendor = "amd";
            model = "Radeon 780M";
            pciAddress = "0000:c8:00.0";
        };
        hardware.gpu = {
            vendor = "amd";
            model = "Radeon RX 9070 XT";
            pciAddress = "0000:03:00.0";
        };
        hardware.monitors = {
            gem12 = {
                name = "PNP(HC_) GEM12         0x00A20401";
                mode = "1920x1080@60.00";
                scale = 2.0;
                internal = true;
                placement = {
                    relativeTo = "primary";
                    side = "right";
                    align = "center";
                    order = 100;
                };
                connectors = [ "eDP-1" ];
            };
            oled = {
                name = "Woodwind Communications Systems Inc SF13TO demoset-1";
                mode = "1920x1080@60.00";
                scale = 1.0;
                placement = {
                    relativeTo = "primary";
                    side = "right";
                    align = "center";
                };
                connectors = [
                    "DP-1"
                    "DP-2"
                    "HDMI-A-1"
                    "HDMI-A-2"
                ];
                touch = [ "ilitek-ilitek-tp" ];
            };
        };
    };
}
