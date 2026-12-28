{ inputs, lib, ... }:
let
  playahPort = 8080;
  playahAddress = "100.64.0.21:${toString playahPort}";
in
{
  # A standalone client for the tailnet. The account token stays on the desktop.
  perSystem =
    { pkgs, system, ... }:
    lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      packages.playah = inputs.playah.lib.mkPlayer {
        inherit system;
        server = "http://${playahAddress}";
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
