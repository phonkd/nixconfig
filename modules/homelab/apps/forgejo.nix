# Forgejo: the homelab's git forge. Tailnet/LAN-only (git.home.phonkd.net);
# see plans/forgejo.md for why Forgejo and why internal.
{
  self,
  inputs,
  ...
}:
{
  flake.nixosModules."homelab-forgejo" =
    {
      config,
      pkgs,
      lib,
      noughtyLib,
      ...
    }:
    let
      domain = "git.home.phonkd.net";
      httpPort = 3000;
      # Port 22 on 201's tailnet IP belongs to Tailscale SSH (`--ssh`,
      # modules/tailnet.nix). It authorises by tailnet identity and can't run
      # the forced `forgejo serv` command that git-over-ssh needs, so git uses
      # Forgejo's own SSH server on a port of its own instead of the system
      # sshd. The ssh client block for this host (types/minimal) sets the port,
      # so `git@git.home.phonkd.net:owner/repo.git` works without it.
      sshPort = 2222;
    in
    lib.mkIf (noughtyLib.hostHasTag "homelab-server") {
      phonkds.modules.forgejo = {
        ip = "127.0.0.1";
        port = httpPort;
        dashboard.enable = true;
        traefik = {
          enable = true;
          inherit domain;
          # Forgejo has its own login. Authelia is only the outer lock: it is
          # bypassed from `internal` (authelia.nix) and denies everything
          # else, backing up ipfilter. Bypass also keeps git-over-HTTPS
          # working, since forward-auth would break non-browser clients.
          auth = true;
          ipfilter = true;
        };
      };

      services.forgejo = {
        enable = true;
        # Follow the regular release line. Review major upgrades before updating the lock.
        package = inputs.nixpkgs-forgejo.legacyPackages.${pkgs.stdenv.hostPlatform.system}.forgejo;
        database.type = "sqlite3";
        lfs.enable = true;

        # Consistent snapshot (repos + sqlite + config) for the future offsite
        # backup (plans/offsite-backup.md) to pick up. Daily, kept 7 days.
        dump = {
          enable = true;
          type = "tar.zst";
          age = "7d";
        };

        settings = {
          DEFAULT.APP_NAME = "phonkd git";
          server = {
            DOMAIN = domain;
            ROOT_URL = "https://${domain}/";
            HTTP_ADDR = "127.0.0.1";
            HTTP_PORT = httpPort;

            START_SSH_SERVER = true;
            SSH_PORT = sshPort; # shown in clone URLs; listen port follows it
            BUILTIN_SSH_SERVER_USER = "git"; # git@ URLs, not forgejo@
            # The built-in server reads keys from the DB. Without this Forgejo
            # would still write ~forgejo/.ssh/authorized_keys for a system
            # sshd that isn't used for git.
            SSH_CREATE_AUTHORIZED_KEYS_FILE = false;
          };
          service.DISABLE_REGISTRATION = true;
          session.COOKIE_SECURE = true;
          # Traefik connects from 127.0.0.1, which Forgejo already trusts as a
          # reverse proxy by default (REVERSE_PROXY_TRUSTED_PROXIES).
        };
      };

      # Tailnet only. *.home.phonkd.net resolves to 201's tailnet IP for every
      # client (split DNS), so nothing needs this on the LAN interface.
      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ sshPort ];
    };
}
