{ config, pkgs, inputs, lib, ... }:

{
    programs.zsh.enable = true;
    programs.direnv.enable = true;

    # Set up user and enable sudo
    sops.secrets.userpass = {
        sopsFile = ../../../secrets/hosts/${config.networking.hostName}.yaml;
        neededForUsers = true;
    };
    users.users.${config.metadata.user} = {
        extraGroups = [ "input" "wheel" "networkmanager" "storage" "adbusers" "docker" "tss" ];
        shell = pkgs.zsh;
        isNormalUser = true;
        uid = 1000;
        hashedPasswordFile = config.sops.secrets.userpass.path;
        openssh.authorizedKeys.keys = [
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIA/qy9bDzKgpuIyHMalEPhMFgJ9hamF2LhR0kfk+2Et7"
        ];
    };

    sops.secrets."strata/api-key" = {
        sopsFile = ../../../secrets/hosts/homelab.yaml;
        owner = config.metadata.user;
    };

    sops.secrets."openrouter/api-key" = {
        sopsFile = ../../../secrets/shared/personal.yaml;
        owner = config.metadata.user;
    };

    # Set correct ownership for games, music and steam directories
    systemd.tmpfiles.rules = [
        "d /home/${config.metadata.user}/games 0755 ${config.metadata.user} users -"
        "d /home/${config.metadata.user}/music 0755 ${config.metadata.user} users -"
        "d /home/${config.metadata.user}/.local 0755 ${config.metadata.user} users -"
        "d /home/${config.metadata.user}/.local/share 0755 ${config.metadata.user} users -"
        "Z /home/${config.metadata.user}/.local/share - ${config.metadata.user} users -"
    ];

    # Set up locales (timezone and keyboard layout)
    i18n.defaultLocale = "en_US.UTF-8";
    console = {
        earlySetup = true;
        packages = [ pkgs.terminus_font ];
        font = "ter-v32b";
        keyMap = "us";
    };

    # Manual timezone configuration using SOPS secret (to avoid VPN location detection)
    services.automatic-timezoned.enable = false;
    sops.secrets.timezone = {
        sopsFile = ../../../secrets/hosts/${config.networking.hostName}.yaml;
    };
    systemd.services.set-timezone = {
        description = "Set timezone from encrypted secret";
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];
        serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
        };
        script = ''
            TIMEZONE=$(${pkgs.coreutils}/bin/cat ${config.sops.secrets.timezone.path})
            ${pkgs.systemd}/bin/timedatectl set-timezone "$TIMEZONE"
        '';
    };
}
