{ inputs, ... }:
let
  domain = "soundport.home.phonkd.net";
  ip = "100.64.0.21";
  port = 8790;
in
{
  # 201-mono terminates HTTPS. The backend hop also carries provider
  # credentials, so use the mesh instead of the VM's LAN address.
  flake.nixosModules.soundport-proxy = {
    phonkds.modules.soundport = {
      inherit ip port;
      traefik = {
        inherit domain;
        enable = true;
        ipfilter = true;
      };
    };
    # The callback query can contain an authorization code and state.
    services.traefik.dynamicConfigOptions.http.routers.soundport.observability = {
      accessLogs = false;
      tracing = false;
    };
  };

  # Only 206-dev imports the upstream module. Accounts, grants and uploads
  # have a dedicated service user and database independent of Playah.
  flake.nixosModules.soundport-server = {
    imports = [ inputs.soundport.nixosModules.default ];
    services.soundport = {
      enable = true;
      origin = "https://${domain}";
      listenAddress = "${ip}:${toString port}";
    };
    networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ port ];
    systemd.services.soundport = {
      after = [ "tailscaled.service" ];
      startLimitIntervalSec = 0; # the overlay address can appear late at boot
      # Tailscale accepts trusted peers before the NixOS firewall. Keep the
      # HTTP listener behind Traefik while allowing MagicDNS for OAuth.
      serviceConfig = {
        IPAddressDeny = "100.64.0.0/10";
        IPAddressAllow = [
          "100.64.0.5"
          "100.100.100.100"
        ];
      };
    };
    services.postgresqlBackup.databases = [ "soundport" ];
    systemd.timers.postgresqlBackup-soundport.timerConfig.Persistent = true;
  };
}
