# Tailscale 1.106 rollout

**Repo(s):** `nixconfig`, then `agent-vms` for 204-agent

**Status:** in-progress

## Goal

Upgrade Headscale to 0.29.8 so Tailscale 1.106 clients negotiate the correct
per-peer handshake, then bring every reachable managed node to Tailscale 1.106.3
and verify SSH over the tailnet.

## Approach

Fix the coordinator first and prove the previously broken z14-to-1.104 path.
Only then update clients sequentially, using non-Tailscale deployment addresses
so a `tailscaled` restart cannot sever activation. The existing
`services.tailscale.package` already follows `nixpkgs-unstable`; no package
override is needed.

## Steps

- [x] Pin Headscale's nixpkgs input to a revision carrying 0.29.8 and deploy
  observability over its public address.
- [x] Verify Headscale 0.29.8 and SSH from z14 to a 1.104 peer.
- [x] Advance `nixpkgs-unstable` to the revision carrying Tailscale 1.106.3.
- [x] Enable the CUDA binary cache on 205-builder for offloaded CUDA packages.
- [x] Deploy 205-builder, 203-media, 201-mono, and ext-mail individually over
  LAN/public addresses, checking Tailscale SSH after each activation.
- [ ] Update and deploy the standalone 204-agent flake. Blocked: its nixconfig
  input follows GitHub while this checkout is deliberately not pushed, and its
  own guidance permits only an on-host Hermes rebuild. It remains on 1.104.5;
  Tailscale SSH to it is verified.
- [x] Verify every reachable node's Tailscale version and SSH connectivity.

## Open decisions

The user chose the fleet-wide upgrade after the coordinator fix. Offline blac
and the Mac cannot be deployed now; they will receive the package on their next
rebuild. z14 already runs 1.106.3.

## Risks / rollout

Headscale 0.29.6 causes Tailscale 1.106 clients to attempt hybrid handshakes
with older peers that cannot answer them. Do not deploy clients before the
coordinator. The 203 rollout also selects Seerr 3.5.2 from unstable because
its current nixflix module rejects the older stable package. A package
activation restarts `tailscaled`, so use
`deploy <host> --hostname <LAN-or-public-IP>` (plus ext-mail's documented SSH
options), never the tailnet address. Back out by redeploying the preceding
committed generation/input pin if connectivity or service checks regress.
