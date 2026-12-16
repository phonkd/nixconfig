---
name: nixconfig
description: How this NixOS/nix-darwin homelab flake is wired — module auto-import + registry, host topology, the phonkds.modules app registry, traefik/dashboard/sops/observability conventions, port allocations, and the verification workflow. Read before adding a service, exposing something through traefik, touching secrets, or debugging why a module doesn't apply.
---

# Working in this nixconfig repo

This skill covers how the config is *wired*. Operating the running systems —
rebuilding a host with `deploy <host>`, reaching hosts over the headscale/Tailscale
mesh (the sing-box proxy is no longer the homelab path), live service debugging,
Loki/Mimir queries, sops ops — is the companion `nixconfig-ops` skill.

## Architecture: three wiring layers

1. **File discovery**: `flake.nix` uses flake-parts + `import-tree ./modules` — every
   `.nix` file under `modules/` is auto-imported as a *flake-parts* module. Creating a
   file is enough to define things; no per-file import list exists.
2. **Module definition**: each file defines `flake.nixosModules."<name>"` (a NixOS
   module, usually a function taking `{ config, pkgs, lib, noughtyLib, ... }`).
3. **Module activation** — the step that's easy to forget: defining a nixosModule does
   NOT put it in any host. It must be listed either in
   - `modules/builder.nix` → `alwaysImport` (for cross-host modules that self-gate), or
   - a host's `extraModules` in `lib/registry.nix` (host-specific, e.g. `203-media`).

`modules/builder.nix` reads `lib/registry.nix` and emits
`flake.nixosConfigurations.<host>` / `darwinConfigurations.<host>`. Registry entries
carry `kind`, `platform`, `tags`, `extraModules`.

**Self-gating**: alwaysImport modules wrap their config in
`lib.mkIf (noughtyLib.hostHasTag "some-tag")` or `config.noughty.host.is.server` /
`config.noughty.host.name == "..."`. Import each function module via exactly ONE path
(function equality is always false → duplicate option definitions otherwise).

## Hosts and topology

| Host | Tags (relevant) | Notes |
|---|---|---|
| 201-mono | reverse-proxy, homelab-server, observability-sender | tailnet 100.64.0.5; LAN 192.168.3.201. Traefik :443 (api 127.0.0.1:8080, metrics 127.0.0.1:8083), homepage :8082, authelia :9091, vaultwarden :8000, paperless :28981, open-webui :11111, syncthing, garage, DNS |
| 203-media | media-server, gigaplayer-server, observability-sender | tailnet 100.64.0.3; LAN 192.168.1.203 (ens18, default gw) + 192.168.3.203 (ens19, policy-routed table 203). nixflix *arr stack, jellyfin :8096 (NVENC, RTX 3060 Ti passthrough), sabnzbd :8080, slskd :5030, ollama :11434, oCIS :9200, samba shares. nftables firewall: everything open to 192.168.3.201 only |
| observability (Hetzner) | observability-server, headscale coordinator (`hs.phonkd.net`) | tailnet 100.64.0.4 (ssh/deploy ride this). Loki :3100, Mimir :9009, Grafana :3000 served on the tailnet too — the metrics/log data plane moved there when wg-obs (`10.9.0.1`) was retired (`plans/retire-wg-obs.md`) |

`204-agent` lives in the private standalone `phonkd/agent-vms` flake. It imports
shared modules and encrypted secrets from this repository; do not add it back to
the registry. Hermes maintains it from `/var/lib/hermes/workspace/agent-vms`.
`205-builder` remains here because it is shared fleet infrastructure.

## Exposing an app: the phonkds.modules registry

Option type lives in `modules/phonkds-options.nix`: per-app `ip`, `port`, `path`,
`traefik.{enable,domain,auth,ipfilter,extraMiddlewares,scheme,transport}`,
`dashboard.{enable,icon,link,widget}`. Producers write entries; the consumers
(`homelab-traefik`, `homelab-dashboard`) read them **on the reverse-proxy host**, so:

- App on 201 itself: one block gated on `homelab-server`, ip `127.0.0.1`
  (see `vaultwarden.nix`, `paperless.nix`).
- App on another host: `lib.mkMerge` of TWO blocks — routing/dashboard gated on
  `reverse-proxy` (ip = the other host's 192.168.3.x), workload gated on the host's
  tag (see `arr-slime.nix`, `apps/ocis.nix`).
- Thing not managed by nix at all (router, PVE): routing-only entry in
  `apps/orphans.nix`.

Traefik conventions: public domains `*.w.phonkd.net`, internal `*.home.phonkd.net`
with `ipfilter = true` (the old `*.int.w.phonkd.net` scheme is retired — see
`plans/home-domain-migration.md`). Internal names resolve to 201's **tailnet** IP
`100.64.0.5`, pushed to every client as a headscale split-DNS route, so
`ipfilter = true` keeps working away from home; they are therefore tailnet-only.
Available middlewares: `forward-auth` (authelia, `*.w.phonkd.net`),
`forward-auth-home` (authelia, `*.home.phonkd.net` — a session cookie is only
valid for the parent domain that set it, so traefik picks by suffix),
`ip-filter`, `pve-headers`, `vnc-root-rewrite`. Every websecure router also gets
`security-headers` (HSTS, nosniff, referrer policy) from the entrypoint, and the
default TLS option is `sniStrict`: a name with no cert (or a bare-IP client) gets
no handshake, not the default cert. Self-signed HTTPS backend → `scheme = "https"` +
`transport = "insecureTransport"`. Homepage live widgets need the API key in
`sops.templates."homepage.env"` as `HOMEPAGE_VAR_<APP>_KEY` (reverse-proxy block of
arr-slime.nix).

## Secrets (sops-nix, partly via clan)

**Two stores since 2026-10-01** (plans/clan-lol-migration.md, Phase 2a):

- `sops/secrets/<name>/secret` — clan's store. Every secret a **server** uses
  is linked there to that server (`sops/secrets/<name>/machines/<host>`), and
  clan then declares `sops.secrets.<name>` from that file, overriding
  `secret.yaml` for it. Consumer modules didn't change.
- `modules/homelab/global-secrets/secret.yaml` — still the source for z14,
  blac and the Mac, and still `defaultSopsFile`.

**Changing an existing server secret in `secret.yaml` alone silently does
nothing on the server.** Change it in clan too (`clan secrets set <name>`, from
`nix develop`), keep `secret.yaml` in step for the desktops, then run
`scripts/clan-secrets-migrate.sh validate` — it doubles as the drift check
between the two. A **new** secret can still go into `secret.yaml` the old way:
nothing links it, so it falls through to `defaultSopsFile`. Never run `clan`
with `--debug` near secrets: it echoes stdin.

One shared age key decrypts everything (the Mac's and every host's
`~/.config/sops/age/keys.txt`, registered in clan as user `phonkd` and as each
machine).

Add a secret non-interactively:
```
sops set modules/homelab/global-secrets/secret.yaml '["name-of-secret"]' '"value"'
```
Then per host: `sops.secrets."name" = { };` (+ `owner` if a service user reads it),
and compose env files with `sops.templates."x.env".content` using
`config.sops.placeholder."name"`.

## Observability

Senders (tag `observability-sender`) run Alloy: journal → Loki push, embedded
`prometheus.exporter.unix` + process-exporter (:9256) → Mimir remote_write
(pipeline `prometheus.remote_write.nixvms` in `modules/observability.nix`).

- **Extra scrape jobs**: Alloy loads every `*.alloy` file in `/etc/alloy` into ONE
  shared namespace — drop `environment.etc."alloy/foo.alloy"` from any module and
  reference `prometheus.remote_write.nixvms.receiver` directly. Gate it on
  `observability-sender` so the reference can't dangle (traefik.nix does this).
- **Logs without journald**: Loki ingests OTLP natively at
  `http://100.64.0.4:3100/otlp/v1/logs` (traefik ships app+access logs this way;
  `experimental.otlpLogs = true` still required as of traefik 3.7).
- **Reading Loki** (debugging): query API at `http://100.64.0.4:3100`
  (`/loki/api/v1/query_range`, `.../labels`), reachable over the tailnet. Labels:
  `component, hostname, job, service_name, unit`. Journal lines are
  `{service_name="loki.source.journal"}` filtered by `unit="foo.service"`.
  Traefik access logs are `{service_name="traefik"}` with each access-log field
  exposed as structured metadata — filter on them, e.g.
  ``{service_name="traefik"} | RequestHost=`home.phonkd.net` ``. Useful fields:
  `RequestHost, RequestPath, RouterName, ServiceURL, ClientHost,
  DownstreamStatus, OriginStatus`. **`OriginStatus` = what the backend returned**
  vs `DownstreamStatus` = what traefik sent the client — the two diverging (or
  `OriginStatus` being an app error like 400/502) isolates a backend fault from a
  traefik/routing fault. (This is how the HA `home.phonkd.net` 400 was traced to
  Home Assistant's `trusted_proxies` rejection, not traefik.)
- **Alert rules**: pushed by `mimir-rules-sync` via mimirtool. `rules sync` is a
  mirror op — ALWAYS scope with `--namespaces=...` or it deletes every other
  namespace in the tenant (bit us live once).

## Port allocation — check before binding

Grep first: `grep -rn "<port>" modules --include="*.nix" | grep -v worktrees`.
Collisions already hit: homepage owns **8082** on 201 (nixpkgs default — traefik
metrics had to move to 8083); node_exporter owns **9100** on every sender — oCIS's
internal web service collided and was moved to 9101 via `WEB_HTTP_ADDR`. oCIS
fullstack squats most of 9110–9282 plus 33177/45023/45363/46833/46871 on 203.
8080 is traefik's api on 201 AND sabnzbd on 203 (different hosts, fine).

## Unfree packages

No blanket `allowUnfree` in system modules — use the scoped predicate per host block:
```nix
nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [ "ocis_5-bin" ];
```
(pattern: `aislop.nix`, `apps/ocis.nix`).

## Workflow rules (user-established)

Sizing and the land-on-`main`-then-`deploy` path that both sizes share live in
`CLAUDE.md` at the repo root, which is always in context. Small to medium: just do
it. Large (new service/module/host, cross-repo, schema, `201-mono`, multi-host): a
`plans/` plan first, then the same path. Below is the detail behind that.

- **Never verify with full evals** — no `nixosConfigurations.<x>` toplevel builds or
  getFlake harnesses. `nix-instantiate --parse <file>` + grep for dangling refs is
  the ceiling. Rebuilds happen via `deploy <host>` (deploy-rs, `modules/deploy.nix`,
  builds offload to 205-builder; see `nixconfig-ops`). After committing, the
  agent runs `deploy <host>` itself (incl. `deploy 201`) and reports the result
  — the user authorized this; don't hand the command back.
- Verify NixOS option names against the real module source, not from memory. Locate
  nixpkgs: `nix eval --raw .#nixosConfigurations."203-media".pkgs.path`, then read
  `<path>/nixos/modules/...`.
- **Ask before hand-rolling a systemd unit or overriding a package.** This covers a
  custom `systemd.services.<x>`/`systemd.user.services.<x>` (or timer) written for
  something a module could run, and any `overrideAttrs`, `override`, overlay, or
  vendored/copied derivation that patches, bumps, or reworks a nixpkgs package.
  An option usually already exists (a nixpkgs/home-manager module, an upstream
  flake's module, a `package`/`extraArgs`/`settings` knob), or the gap belongs
  upstream as a nixpkgs/home-manager PR rather than as a local fork that rots. So
  before writing one, stop and ask the user: say what you searched (module source,
  `inix`, upstream issues/PRs), what you found or didn't find, and the options —
  use an existing option, upstream a PR (and carry a temporary override until it
  merges), or go local. Wait for the answer. This is the one standing exception to
  "don't hand back work you can finish". It doesn't cover setting fields on a unit a
  module already defines (`systemd.services.<x>.serviceConfig.…`,
  `after`/`wants`), or the `package = …` option a module provides for swapping
  packages.
- **Work always lands on local `main`, and `main` is never pushed.** Several routes,
  all ending in the same place:
  - Working in the normal checkout: commit straight to `main`. No feature branch,
    no PR — most changes here are small homelab tweaks and PR ceremony is pure
    overhead for a single-user repo.
  - Working on a branch in the normal checkout: merge it into `main` when done.
  - Working in a worktree (background/parallel agent sessions are forced into one):
    commit on the branch, then **`ExitWorktree` with `action: "keep"`** — that
    returns the session to the main checkout with the worktree left on disk — and
    merge from there. The harness does refuse `git -C <main checkout> …` while you
    are still *inside* the worktree, but exiting first is a legitimate route out,
    not a workaround, and it is the expected way to finish. Verify afterwards that
    `main` actually moved (`git log --oneline -1`).

    Only if that genuinely fails, end the job with the merge staged for one paste,
    naming the branch, and say plainly that the commit is not yet on `main`:

    ```
    cd ~/git/nixconfig && git merge --no-ff worktree-<name>
    ```

  The failure to avoid is stopping at "it's committed on branch X, cherry-pick it
  whenever" with no merge line and no flag that the work is still parked. `deploy`
  builds from a checkout, so until it lands on `main` nothing can be applied — a
  commit stranded on a branch is not delivered work.

  **Worktrees can branch from a stale HEAD.** `EnterWorktree` has been seen basing
  a new worktree on an older commit than `main`, which turns the merge into a
  surprise divergence that drags unrelated commits along. Check `git log --oneline -1`
  right after entering, and `git reset --hard main` if it isn't on `main`.

  Merge with `--no-ff` so the branch stays legible in history; a fast-forward is
  fine for a single commit. If `main` has uncommitted work in the way (it often
  does — that's usually why the session was isolated), say which paths conflict and
  hand back the merge rather than stashing around it: the stash stack is shared with
  every other worktree and popping it can steal another session's changes.

  **Never `git push`** — not to `main`, not anywhere, unless the user asks in so many
  words. Applying a change is `deploy <host>` from the Mac (see `nixconfig-ops`),
  which builds from the local committed HEAD and activates the target directly;
  there is no push-to-GitHub or pull-on-target step anywhere in that path.

  Only open a PR when the user says so, or the change is large/risky enough that a
  review pass genuinely matters (e.g. something that could break the reverse-proxy
  host or take down multiple hosts at once). Don't `gh pr create` unprompted even
  then — the user opens/merges PRs themselves.
- GitHub's "Potential fix for pull request finding" autofix commits have invented
  nonexistent options before (`services.ocis.settings`) — if a merged branch breaks,
  diff against your own last commit first.
- Commits: imperative summary + a body explaining *why*, matching existing style.
