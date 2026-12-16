# Internet-facing packages per host: the input to the weekly CVE scan
# (scripts/public-cve-scan.sh, .github/workflows/public-cve-scan.yml).
#
# vulnix over a whole system closure reports every compiler, library and
# build tool that ever touched it, which nobody acts on. This lists only what
# handles untrusted input from the internet, and the scan checks exactly these
# derivations (--no-requisites). Every value is read from the host's real
# config, so the pins (traefik/tailscale/jellyfin from nixpkgs-unstable,
# headscale from nixpkgs-headscale) are what gets scanned, not the stable
# default.
#
# "Public" = reachable without the tailnet or the LAN:
#   - a port open on a Hetzner box's public interface (observability, ext-mail);
#   - a route on 201's traefik with ipfilter = false (the home router forwards
#     80/443 to 201). Routes with auth = true are left out: an unauthenticated
#     request stops at traefik + authelia, both listed;
#   - tailscale everywhere: udp/41641 open (modules/tailnet.nix), and it talks
#     to the public coordinator.
# sshd on the home hosts is LAN/tailnet-only; only the Hetzner :5432 one counts.
# The kernel is out on purpose: its CNA files thousands of CVEs a year, mostly
# for drivers a host never loads.
#
# Only hosts that evaluate on a CI runner belong here. blac and z14 import
# /etc/nixos/hardware-configuration.nix; their tailscale is the same unstable
# package the servers run.
{ self, lib, ... }:
let
  perHost = {
    "201-mono" =
      { config, ... }:
      {
        traefik = config.services.traefik.package;
        authelia = config.services.authelia.instances.main.package; # auth.w + auth.home
        vaultwarden = config.services.vaultwarden.package; # vw.w, auth = false
        garage = config.services.garage.package; # s3.phonkd.net web endpoint
        # Not a listener, but it parses attacker-controlled traefik/sshd log lines.
        crowdsec = config.services.crowdsec.package;
      };

    "203-media" =
      { config, ... }:
      {
        # jellyfin.w, auth = false. nixflix runs its own unit, so
        # services.jellyfin.package would be the wrong (unused) package.
        jellyfin = config.nixflix.jellyfin.package;
      };

    "205-builder" = _: { };

    "206-dev" =
      { config, ... }:
      {
        caddy = config.services.caddy.package; # dl.phonkd.net
      };

    observability =
      { config, ... }:
      {
        headscale = config.services.headscale.package; # tcp/80,443 + udp/3478
        # grafana.phonkd.net on 201's traefik: ipfilter = false, auth = false.
        grafana = config.services.grafana.package;
        openssh = config.services.openssh.package; # :5432
      };

    ext-mail =
      { config, pkgs, ... }:
      let
        radicale = config.services.radicale.package;
      in
      {
        postfix = config.services.postfix.package; # 25/465/587
        dovecot = config.services.dovecot2.package; # 143/993
        rspamd = config.services.rspamd.package; # reads every inbound message
        nginx = config.services.nginx.package; # mail., cal., matrix.phonkd.net
        # cal.phonkd.net, behind radicale's own auth. null means pkgs.radicale.
        radicale = if radicale == null then pkgs.radicale else radicale;
        # NVD files Synapse under product "synapse"; vulnix matches on the
        # derivation name ("matrix-synapse") and would never find one. Scan a
        # never-built stand-in carrying the NVD name and the real version.
        synapse = derivation {
          name = "synapse-${lib.getVersion config.services.matrix-synapse.package}";
          inherit (pkgs.stdenv.hostPlatform) system;
          builder = "/bin/false";
        };
        # postfix, dovecot and nginx terminate TLS with OpenSSL; every other
        # public TLS endpoint here is Go (traefik, headscale). glibc stays out:
        # its network-facing part is the stub resolver, which only reads our
        # own resolvers' answers, and nixpkgs backports its fixes without the
        # version bump vulnix compares, so it would be mostly noise.
        inherit (pkgs) openssl;
        openssh = config.services.openssh.package; # :5432
      };
  };
in
{
  # host -> { label = package; }
  flake.publicSurface = lib.mapAttrs (
    host: f:
    let
      sys = self.nixosConfigurations.${host};
    in
    f { inherit (sys) config pkgs; } // { tailscale = sys.config.services.tailscale.package; }
  ) perHost;
}
