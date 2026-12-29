{ inputs, lib, ... }:
let
  playahPort = 8080;
  playahAddress = "100.64.0.21:${toString playahPort}";
  # The workstation service already runs the paired receiver. Only the
  # desktop package needs its paths. Keep all receiver files on the desktop.
  desktopState = "/home/phonkd/work/tries/playah-iteration2/.playah";
in
{
  # A standalone client for the tailnet. The account token stays on the desktop.
  perSystem =
    { pkgs, system, ... }:
    lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      packages.playah = inputs.playah.lib.mkPlayer {
        inherit system;
        server = "http://${playahAddress}";
        soloist = {
          dataDir = "${desktopState}/soloist";
          binary = "${desktopState}/soloist-dist/soloist";
        };
      };
    };

  flake.nixosModules."206-dev" =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      imports = [ inputs.playah.nixosModules.default ];

      config = lib.mkIf (config.noughty.host.name == "206-dev") {
        label.labels = [ "vm" ];
        networking.hostName = "206-dev";
        networking.interfaces.ens18.ipv4.addresses = [
          {
            address = "192.168.3.206";
            prefixLength = 24;
          }
        ];
        security.sudo.wheelNeedsPassword = false;
        networking.networkmanager.dhcp = "internal";
        networking.firewall.allowedTCPPorts = [ 22 ];
        networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ playahPort ];
        services.playah = {
          enable = true;
          listenAddress = playahAddress;
          youtubeMusic.enable = true;
        };
        # Use Soundport's HTTPS origin via Traefik without opening mesh DNS to 206.
        networking.hosts."100.64.0.5" = [ "soundport.home.phonkd.net" ];
        # Only the file path goes into the unit. The listener key stays on 206.
        systemd.services.playah.environment.PLAYAH_SOUNDPORT_FILE = "/var/lib/playah/soundport.json";
        services.postgresql = {
          settings.listen_addresses = lib.mkForce "";
          # Match the original library's collation at cluster creation.
          initdbArgs = [
            "--locale=C"
            "--encoding=UTF8"
          ];
        };
        services.postgresqlBackup = {
          enable = true;
          databases = [ "playah" ];
          pgdumpOptions = "--no-owner --no-privileges";
        };
        systemd.timers.postgresqlBackup-playah.timerConfig.Persistent = true;
        sops.age.keyFile = lib.mkForce null;
        environment.systemPackages = with pkgs; [
          config.services.playah.package
          gh
          git
          jq
          ripgrep
          tmux
        ];
      };
    };
}
