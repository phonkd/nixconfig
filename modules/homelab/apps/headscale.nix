# Headscale — self-hosted Tailscale control plane for the homelab mesh.
#
# Runs on observability (public Hetzner box, tag "observability-server"). Every
# server enrols as a Tailscale client (modules/tailnet.nix) and reaches every
# other by MagicDNS name over WireGuard, regardless of physical network. See
# plans/headscale-mesh.md. Fully self-hosted: embedded DERP relay, so nothing
# but the clients themselves touches Tailscale's infra.
#
# Coordinator is internet-facing (unlike obs's other services, tailnet-only):
#   - tcp/443  HTTPS control API + embedded DERP-over-HTTPS + ACME TLS-ALPN-01
#   - udp/3478 STUN (embedded DERP NAT traversal)
# A public DNS A record hs.phonkd.net -> obs public IP must exist BEFORE first
# deploy, or the ACME cert fails and headscale won't serve HTTPS. If obs sits
# behind a Hetzner cloud firewall, open these there too.
#
# ACL / Tailscale-SSH policy is managed at runtime (`policy.mode = "database"`,
# `headscale policy set`), NOT baked here: the coordinator must start cleanly
# before any user exists, and a malformed file policy would block startup. The
# canonical policy is version-controlled next door in headscale-policy.hujson
# and applied out of band after enrolment (see plans/headscale-mesh.md step 6).
{ inputs, ... }:
{
  flake.nixosModules.headscale-server =
    {
      lib,
      noughtyLib,
      pkgs,
      ...
    }:
    lib.mkIf (noughtyLib.hostHasTag "observability-server") {
      services.headscale = {
        enable = true;
        package = inputs.nixpkgs-headscale.legacyPackages.${pkgs.stdenv.hostPlatform.system}.headscale;
        address = "0.0.0.0";
        port = 443;
        settings = {
          server_url = "https://hs.phonkd.net";

          dns = {
            base_domain = "ts.phonkd.net"; # MagicDNS suffix; != server_url host
            magic_dns = true;
            override_local_dns = false; # don't hijack clients' resolvers

            # Split DNS: send ONLY home.phonkd.net (the internal, ipfilter =
            # true services) to 201's dnsmasq over the tailnet — a per-domain
            # addition, so override_local_dns = false above stays honoured.
            # This is what makes `ipfilter = true` usable away from home: 201's
            # dnsmasq answers 100.64.0.5 for this domain (modules/dns.nix), so
            # the client connects over the tailnet and traefik sees a
            # 100.64.0.x source, which `ip-filter` already allows; otherwise a
            # remote client resolves an RFC1918 address it can't route to.
            # A wildcard is why this is a split route rather than
            # dns.extra_records, which is per-name.
            nameservers.split = {
              "home.phonkd.net" = [ "100.64.0.5" ];
            };
          };

          tls_letsencrypt_hostname = "hs.phonkd.net";
          # Validated on the :443 listener itself, so tcp/80 stays closed.
          tls_letsencrypt_challenge_type = "TLS-ALPN-01";

          # Defaults to ":50443" on all interfaces; the CLI uses the socket.
          grpc_listen_addr = "127.0.0.1:50443";

          # Embedded DERP — no dependency on tailscale.com relays.
          derp = {
            urls = [ ];
            auto_update_enabled = false;
            server = {
              enabled = true;
              region_id = 999;
              region_code = "headscale";
              region_name = "Headscale Embedded DERP";
              verify_clients = true; # relay only our own nodes (pin the default)
              stun_listen_addr = "0.0.0.0:3478";
              automatically_add_embedded_derp_region = true;
            };
          };

          policy.mode = "database";
        };
      };

      networking.firewall.allowedTCPPorts = [ 443 ];
      networking.firewall.allowedUDPPorts = [ 3478 ];
    };
}
