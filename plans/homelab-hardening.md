# Homelab hardening — public edge, tailnet trust, CVE alerting

**Repo(s):** nixconfig   **Status:** done (2026-12-17; follow-ups below)

## Goal

Not "zero CVEs", but zero *relevant* ones: anything reachable from the internet
is patched or alerted on, and a single compromised or lost device can no longer
reach (or root) the whole fleet.

## Attack surface (measured 2026-12-14)

| Exposure | Where | Notes |
|---|---|---|
| tcp/443 → traefik | 201-mono via home WAN | only port forwarded; 22/80/8080 closed from outside |
| public `*.w.phonkd.net` routes | 201 → backends | jellyfin, vaultwarden, authelia portals, garage web, dl-index |
| headscale tcp/443, tcp/80, udp/3478 | observability | control plane + embedded DERP |
| sshd tcp/5432 | observability, ext-mail | keys only, break-glass |
| mail/matrix | ext-mail | 25/80/443/465/993 |
| tailscale udp/41641 | every node | `openFirewall = true` |

Inside the tailnet, the ACL was `* → *:*` and Tailscale SSH let every member
device log in as root everywhere, and servers enrol with a long-lived reusable
untagged key. One leaked key or one compromised device = root on every host.

## Approach — three PRs, one per concern

1. **Tailnet trusted devices + headscale hardening** (`hardening/tailnet-trusted-devices`).
   Tag-based ACL: `tag:trusted` (z14, blac, phone) gets SSH + everything;
   servers are `tag:server` with only the server↔server flows the config
   actually uses (204-agent gets no SSH out); every other user device — and
   anything newly enrolled — gets 201:443 + 201:53 + exit node only. The Mac is
   not trusted. Headscale: only setting changes verified against v0.29.8. Policy
   stays `mode = "database"`; staged, lockout-safe rollout in the PR body.
2. **Edge hardening on 201** (`hardening/edge`). Vaultwarden signups off;
   traefik API entrypoint off the tailnet (loopback); remove the dead `wg0`
   (no peer ever handshaked) and its `10.8.0.0/16` trust entries; close unused
   :80; TLS ≥ 1.2 + conservative security headers; authelia log level/
   regulation; crowdsec coverage of the two public login pages if the hub
   parsers fit. Also fixes crowdsec never having parsed a traefik line
   (413k read, 0 parsed on 2026-12-14), so its HTTP scenarios never fired.
3. **Public-service CVE scan in CI** (`security/public-cve-scan`). Approved
   custom glue. vulnix on *only* the internet-facing packages, read from the hosts'
   real config so unstable/separate pins are covered. Weekly run keeps one GitHub
   issue up to date; the weekly flake-update PR gets a "CVEs before → after"
   section so it is obvious when merging + deploying matters. Supersedes
   `plans/vulnix-cve-scanning.md`. Also makes flake-update green again (red
   since 2026-10-24 on inputs CI can't fetch).

The move off nixos-26.05 (EOL 2026-12-31) was planned as a fourth PR, but
landed on `main` separately (`plans/nixos-26.11.md`). The Jellyfin 502 found
while reviewing (12.4 bound to loopback) was fixed there too (`5ca95f2`).

## Steps

- [x] PR #65 (edge) merged, `deploy 201` + `deploy 203`, checklist passed.
      CrowdSec now parses traefik lines and fills the http-* buckets; vw
      signups are refused (`is_signup_allowed()` false; the client's
      `disableUserRegistration` stays false only because invitations are on).
- [x] PR #66 (tailnet) merged. Headscale hardening deployed (gRPC on
      loopback, :80 closed). Policy rolled out transitional → tagged →
      final; live policy == repo file. Pre-auth key rotated to a `tag:server`
      key (id 3), old keys 1/2 expired, 9 stale nodes deleted, all servers
      redeployed. Rollout backups: `/var/backups/headscale/trust-rollout/`
      on observability.
- [x] PR #67 (CVE scan) merged.

## Follow-ups (dated)

- [ ] Turn on GitHub Issues, then dispatch `public-cve-scan` once; until
      then its issue step fails.
- [ ] ~2027-01-15: confirm hs.phonkd.net renewed over TLS-ALPN-01 (cert
      expires 2027-02-14); if not, revert the headscale commit of #66.
- [ ] Before 2027-03-16: the `tag:server` pre-auth key expires; only new
      enrolments need it.
- [ ] Not tested live: untrusted-device access (Mac/Windows were offline) and
      the exit node from the phone. Covered by the policy's own tests.
- [ ] agent-vms repo: drop `builder-client` from 204-agent (no SSH to 205).

## Decisions taken (user, 2026-12-14)

- Trusted: z14, blac, brick (phone). Mac and Windows boxes are untrusted.
- Untrusted devices: web + DNS + exit node only.
- CVE alerting: CI vulnix scan only (no tracker subscription).
- Live cleanup (key expiry, stale node deletion) approved for after PR 1 merges.

## Not in scope / follow-ups

- Jellyfin stays public (`auth = false`), by choice; it is in the CVE scan.
- ext-mail hardening beyond the CVE scan.
- Dropping the off-channel pins (traefik/tailscale unstable, headscale pin) once
  26.11 catches up.
- `192.168.2.0/24` in the trust lists: origin unknown, left alone.

## Risks / rollout

- **ACL lockout** is the main risk. Back-out path does not depend on the tailnet:
  `ssh obs-rescue-public` (obs sshd on public :5432) → `headscale policy set` the
  previous file.
- **201 config** may come up wrong-but-reachable (magic rollback won't catch
  that): verify the PR 2 checklist right after deploying.
