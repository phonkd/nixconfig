{
  self,
  inputs,
  ...
}:
{
  flake.nixosModules."homelab-vaultwarden" = { config, pkgs, lib, noughtyLib, ... }:
    lib.mkIf (noughtyLib.hostHasTag "homelab-server") {
      phonkds.modules.vaultwarden = {
          ip = "127.0.0.1";
          port = 8000;
          dashboard.enable = true;
          traefik = {
            enable = true;
            domain = "vw.w.phonkd.net";
            auth = false;
            ipfilter = false;
          };
        };
        # --------------------------------------- #
        services.vaultwarden = {
          enable = true;
          config = {
            DOMAIN = "https://${config.phonkds.modules.vaultwarden.traefik.domain}";
            ROCKET_ADDRESS = "127.0.0.1";
            ROCKET_PORT = 8000;
            # Allow Bitwarden clients to opt into HTTP Basic Auth autofill.
            EXPERIMENTAL_CLIENT_FEATURE_FLAGS = "enable-basic-auth-response";
            # vw.w.phonkd.net is public (no ipfilter, no authelia), and the
            # upstream default lets anyone on the internet register an account.
            SIGNUPS_ALLOWED = false;
            # Append the UTC offset (upstream default omits it). CrowdSec's
            # Dominic-Wagner/vaultwarden-logs parser reads this timestamp and
            # takes an offset-less one as UTC, i.e. an hour off here
            # (crowdsec.nix tails this unit for failed logins).
            LOG_TIMESTAMP_FORMAT = "%Y-%m-%d %H:%M:%S.%3f%z";
          };
        };
        # No firewall opening: ROCKET_ADDRESS is loopback, traefik is the only
        # client.
    };
}
