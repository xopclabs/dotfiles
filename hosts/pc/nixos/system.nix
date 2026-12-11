{ config, pkgs, inputs, lib, ... }:

let
    monitors = config.metadata.hardware.monitors;
    initrdConsoleFont = pkgs.runCommand "ter-v32b.psf" { nativeBuildInputs = [ pkgs.gzip ]; } ''
        gzip -dc ${pkgs.terminus_font}/share/consolefonts/ter-v32b.psf.gz > $out
    '';
in
{
    # Nix settings, auto cleanup and enable flakes
    nix = {
        settings.auto-optimise-store = true;
        settings.allowed-users = [ "xopc" ];
        gc = {
            automatic = true;
            dates = "weekly";
            options = "--delete-older-than 7d";
        };
        extraOptions = ''
            experimental-features = nix-command flakes pipe-operators
            keep-outputs = true
            trusted-users = root xopc
        '';
    };
    nixpkgs.config.allowUnfree = true;

    boot = {
        tmp.cleanOnBoot = true;
        kernelPackages = pkgs.linuxPackages_latest;
        # Reserve the supported TP-Link USB Wi-Fi adapters for Kepyur.
        blacklistedKernelModules = [ "rtw88_8822bu" ];
        initrd = {
            availableKernelModules = [ "amdgpu" ];
            luks.devices.cryptroot = {
                crypttabExtraOpts = [ "tpm2-device=auto" ];
            };
            systemd = {
                contents."/share/consolefonts/ter-v32b.psf".source = initrdConsoleFont;
                extraBin.setfont = "${pkgs.kbd}/bin/setfont";
                services.luks-console-font = {
                    wantedBy = [ "cryptsetup-pre.target" ];
                    before = [ "cryptsetup-pre.target" ];
                    unitConfig.DefaultDependencies = "no";
                    serviceConfig.Type = "oneshot";
                    script = ''
                        # The built-in 5" panel is physically landscape but mounted portrait-ish.
                        # Keep the console unrotated and use a larger font before the LUKS prompt.
                        # echo 0 > /sys/class/graphics/fbcon/rotate_all || true
                        setfont -C /dev/console /share/consolefonts/ter-v32b.psf || true
                    '';
                };
            };
        };
        kernelParams = [
            "fbcon=rotate:0"
        ];
        loader = {
            efi = {
                canTouchEfiVariables = true;
                efiSysMountPoint = "/boot";
            };

            grub = {
                enable = true;
                device = "nodev";
                efiSupport = true;
                enableCryptodisk = false;
                configurationLimit = 30;
            };

            systemd-boot = {
                enable = false;
                editor = false;
            };
            timeout = 2;
        };
    };

    zramSwap.enable = false;

    services.udev.extraRules = ''
        # Give Kepyur WebUSB access to the supported TP-Link adapters.
        SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="2357", ATTR{idProduct}=="0115|0138|012d", OWNER="xopc", MODE="0660"

        # STM32 DFU bootloader access for EdgeTX Buddy
        SUBSYSTEM=="usb", ATTR{idVendor}=="0483", ATTR{idProduct}=="df11", MODE="0660", GROUP="users"

        # Steno stuff
        # Allow read/write to ttyACM0 serial port
        KERNEL=="ttyACM0", MODE="0666"

        # Grant Betaflight USB serial access regardless of the assigned port number.
        SUBSYSTEM=="tty", ATTRS{idVendor}=="0483", ATTRS{idProduct}=="5740", ATTRS{manufacturer}=="Betaflight", OWNER="xopc", MODE="0660"

        # Allow uinput as non-root user (in input group)
        KERNEL=="uinput", GROUP="input", MODE="0660", OPTIONS+="static_node=uinput"
        # Sweep keyboard plover-HID non-root access.
        SUBSYSTEM=="hidraw", ATTRS{driver}=="hid-generic", MODE="0660", GROUP="input"

        # Keep the OCuLink/eGPU RX 9070 XT awake. With amdgpu BOCO runtime PM it
        # can suspend after an output disappears, and then HDMI hotplug may not be
        # detected again until the GPU is manually woken or reset.
        ACTION=="add|change", SUBSYSTEM=="pci", ATTR{vendor}=="0x1002", ATTR{device}=="0x7550", ATTR{power/control}="on"
        ACTION=="add|change", SUBSYSTEM=="pci", ATTR{vendor}=="0x1002", ATTR{device}=="0xab40", ATTR{power/control}="on"

        # SF13TO external touchscreen: ignore the absolute-mouse HID interface so
        # the real multitouch node can deliver wl_touch (taps + one-finger scroll).
        ACTION=="add|change", SUBSYSTEM=="input", KERNEL=="event*", ATTRS{name}=="ILITEK ILITEK-TP Mouse", ENV{LIBINPUT_IGNORE_DEVICE}="1"

        # Per-panel digitizers -> outputs. Use the display description instead of
        # a DRM connector so touch still maps correctly after moving GPU/port.
        # Niri reads WL_OUTPUT via libinput (stock niri ignores it unless patched;
        # see patches/niri/).
        ACTION=="add|change", SUBSYSTEM=="input", KERNEL=="event*", ATTRS{name}=="ILITEK ILITEK-TP", ENV{WL_OUTPUT}="${monitors.oled.name}"
    '';

    hardware = {
        enableRedistributableFirmware = true;
        graphics.enable = true;
    };

    # NFS share client
    fileSystems."/mnt/nas" = {
        device = "192.168.254.10:/mnt/raid_pool/shared";
        fsType = "nfs";
        options = [
            "x-systemd.automount"
            "noauto"
            "nofail"
            "_netdev"
            "x-systemd.mount-timeout=3s"
            "x-systemd.idle-timeout=60s"
        ];
    };

    services.upower.enable = true;
    # Automounting
    services.gvfs.enable = true;
    services.devmon.enable = true;
    services.udisks2.enable = true;

    powerManagement.enable = true;
    services.thermald.enable = true;
    services.power-profiles-daemon.enable = true;
    services.fwupd.enable = true;

    # Docker support
    virtualisation.docker = {
        enable = true;
        enableOnBoot = true;
        rootless.enable = true;
    };

    # System env variables
    environment.variables = {
        NIXOS_CONFIG = "$HOME/dotfiles/hosts/pc/nixos/configuration.nix";
        NIXOS_CONFIG_DIR = "$HOME/dotfiles";
        NH_FLAKE = "$HOME/dotfiles/hosts/pc";
        GTK_RC_FILES = "$HOME/.local/share/gtk-1.0/gtkrc";
        GTK2_RC_FILES = "$HOME/.local/share/gtk-2.0/gtkrc";
        MOZ_ENABLE_WAYLAND = "1";
        EDITOR = "nvim";
        TERM = "xterm-kitty";
    };

    # Do not touch
    system.stateVersion = "24.11";
}
