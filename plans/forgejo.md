# Forgejo on 201-mono

**Repo(s):** nixconfig   **Status:** done (server side). The client ssh
block lands on z14/Mac at their next rebuild. "Later" items are not scheduled.

## Goal

A self-hosted git forge for private repos, on 201-mono and reachable only over
the tailnet/LAN. Tangled was the first pick but its self-hosted knot is still
moving fast (Rust rewrite, lexicon rename, private repos only in alpha as of
2026-12), so Forgejo is the forge for now. It can push-mirror public repos to
Tangled/GitHub later. GitLab was ruled out as too heavy, Gitea because it is run
by a company as open-core.

## Approach

Plain nixpkgs `services.forgejo`. No flake input, no glue code.

- **Package:** module default `forgejo-lts` (15.x, supported until 2027-07-15).
  The LTS line avoids a major upgrade every quarter.
- **Web:** `127.0.0.1:3000` behind traefik as `git.home.phonkd.net`. It is a
  `*.home.phonkd.net` name, so it is tailnet/LAN-only: split DNS points it at
  100.64.0.5 and `ipfilter = true`. The "outer lock" is the same as for
  paperless/seerr/affine: `auth = true` plus an authelia `bypass` from
  `internal`, so nothing extra is asked from home and everything else gets
  `deny`.
- **SSH:** Forgejo's **built-in** SSH server on `:2222` as user `git`. Port 22
  on 201's tailnet IP belongs to Tailscale SSH (`--ssh`, modules/tailnet.nix),
  which cannot run a forced git command, so the system sshd route is not
  possible over the tailnet. The firewall opens 2222 on `tailscale0` only.
  Clone URL: `ssh://git@git.home.phonkd.net:2222/<owner>/<repo>.git`. The shared
  home-manager ssh config gets a `git.home.phonkd.net` block (port 2222, user
  git, `ProxyCommand none` so the bedag SOCKS catch-all on z14/Mac does not
  swallow it), so `git@git.home.phonkd.net:owner/repo.git` works too.
- **DB:** SQLite. One user, and 201 runs no postgres today. `forgejo dump`
  captures it consistently.
- **Secrets:** none in sops. The module's `forgejo-secrets` unit generates
  SECRET_KEY / INTERNAL_TOKEN / JWT secrets into `/var/lib/forgejo/custom/conf`
  on first start.
- **Accounts:** registration disabled. The admin `phonkd` is created once with
  the CLI and a must-change temporary password.
- **Backups:** `services.forgejo.dump` runs daily to `/var/lib/forgejo/dump`
  (tar.zst) and keeps 7 days. These are local only: the homelab has no offsite
  backup yet (plans/offsite-backup.md), and the dump dir is what that plan
  should pick up.
- **Dashboard:** `dashboard.enable`, default icon `forgejo.png`.

## Steps

- [x] `modules/homelab/apps/forgejo.nix`: `homelab-forgejo`, gated on
      `homelab-server`, with the phonkds.modules entry plus services.forgejo,
      dump and the tailscale0 firewall port.
- [x] Register `homelab-forgejo` in `modules/builder.nix` alwaysImport.
- [x] authelia: add `git.home.phonkd.net` to the own-login bypass rule.
- [x] home-manager ssh client block for `git.home.phonkd.net` in
      `modules/hosts/types/minimal/default.nix`.
- [x] `deploy 201`, then check: unit active, `https://git.home.phonkd.net`
      200, `ssh -p 2222 git@git.home.phonkd.net` answers. (2026-12-16:
      forgejo-lts 15.0.13 up, cert issued on first hit, 2222 answers from z14.)
- [x] Create the admin user, add the `id_ed25519_priv` public key, and run a
      test push/clone over SSH. (Admin `phonkd` <phonkd@phonkd.net> exists
      with must-change-password set. SSH push/clone and HTTPS clone through
      traefik+authelia verified with a throwaway repo, which was then deleted
      along with the bootstrap token.)
- [ ] Rebuild z14 / the Mac so they get the `git.home.phonkd.net` ssh block.
      Until then they send it through the bedag SOCKS catch-all. Needs sudo,
      so the user does this.

## Later (not in this slice)

- **Actions runner**: nixpkgs `services.gitea-actions-runner`/forgejo-runner
  module, registration token in sops, on 205-builder or 206-dev (not 201).
- **Metrics**: `metrics.ENABLED` + a token, and an alloy scrape on 201.
- **Push mirrors** to GitHub/Tangled for public repos.
- **Offsite**: include `/var/lib/forgejo/dump` in the offsite-backup plan.

## Open decisions

- **Internal-only vs public.** I chose internal (`git.home.phonkd.net`). A
  public `git.w.phonkd.net` would mean an internet-facing forge (2026 saw an
  actively exploited Gitea n-day) for no gain while it is single-user. Make it
  public later only if outside contributors are wanted, or mirror out instead.
- **SQLite vs Postgres.** SQLite until there is a reason to change; Forgejo can
  migrate later with `forgejo dump --database postgres`.
- **LTS vs current.** `forgejo-lts` (15.x) vs `forgejo` (17.x). LTS for a quiet
  homelab; switch with `services.forgejo.package = pkgs.forgejo;` if a 16/17
  feature is wanted.

## Risks / rollout

- Touches 201-mono, which fronts everything. The change is additive (a new
  service, a new traefik router, one authelia rule, one firewall port). Magic
  rollback covers loss of connectivity. A broken forgejo unit would not affect
  other routes.
- The new hostname needs a cert. Traefik gets it through the existing
  cloudflare DNS-01 resolver on first request.
- Back out by removing `homelab-forgejo` from alwaysImport and running
  `deploy 201`. State stays in `/var/lib/forgejo`.
