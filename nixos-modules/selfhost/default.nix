{ config, lib, pkgs, inputs, ... }:

with lib;
{
    imports = [
        ./fail2ban.nix
        ./traefik.nix
        ./home-assistant/home-assistant.nix
        ./pihole-unbound/pihole-unbound.nix
        ./postgres.nix
        ./mosquitto.nix
        ./telemetry/telemetry.nix
        ./traccar.nix
        ./nextcloud.nix
        ./minecraft/minecraft.nix
        ./ddns.nix
        ./transmission.nix
        ./arr-stack/arr-stack.nix
        ./wireguard/wireguard.nix
        ./glance.nix
        ./grafana/grafana.nix
        ./scrutiny.nix
        ./borgbackup.nix
        ./keepalived.nix
        ./wallos.nix
        ./calibre-web.nix
        ./ntfy.nix
        ./booklore.nix
        ./immich.nix
        ./shadowing.nix
        ./tandoor-recipes.nix
        ./syncthing.nix
        ./matrix/matrix.nix
        ./reitti.nix
        ./inference/inference.nix
        ./vaultwarden.nix
        ./wallpaper-generator.nix
        ./tinyfax.nix
        ./flight-logger/flight-logger.nix
        ./auto-update.nix
        ./cat-printer/cat-printer.nix
    ];
}

