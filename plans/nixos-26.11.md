# nixos-26.11

**Repo(s):** nixconfig   **Status:** in-progress

> **Phase 2 — Hyprland session to Lua (blocks z14 and blac).** Hyprland 0.57 is
> Lua-only: `ConfigManager.cpp` always builds the Lua config manager and the
> config lookup only finds `hyprland.lua`; `hyprland.conf` is ignored and a
> stock Lua config gets generated instead. An earlier note here assumed 0.57
> still read hyprlang because the package links hyprlang — wrong. HM's
> `configType = "lua"` does not translate our hyprlang-style settings (binds,
> rules, exec-once render as invalid or wrong Lua), so the session is being
> ported to the 0.57 API on branch `hyprland-lua` (worktree, subagent). z14 and
> blac stay on their 26.05 generation until it passes `--verify-config` and
> lands on main. z14's 26.11 closure (kernel, pipewire, quickshell) is
> already built and in z14's store, so only the config changes remain.

## Goal

Move every host off `nixos-26.05` (end of support 2026-12-31) onto `nixos-26.11`.
Hyprland 0.57 and Caelestia 2.6.0 ride along: 26.11 ships Hyprland 0.57.2 with
hy3 0.57.0 built against it, and mesa/portal from the same set, so the desktop
upgrade needs no unstable mixing. Caelestia 2.6.0 requires Hyprland 0.57
(upstream #2260), which is why it waited for this.

## Approach

One release-line change, landed as one commit on `main`, rolled out host by host.

- **Inputs tied to the release** move together: `nixpkgs` → `nixos-26.11`,
  `nix-darwin` → `nix-darwin-26.11`, `simple-nixos-mailserver` → `nixos-26.11`,
  `home-manager` → `release-26.11` (was master, i.e. 27.05 against our stable --
  master asserting unstable package versions is what produced the fzf
  workaround in `shell.nix`).
- **clan-core stays on its 26.05 branch** (no 26.11 branch or tarball exists
  yet; `main` tracks unstable). It already `follows` our nixpkgs, so it runs on
  26.11 by construction. Untested upstream combination; eval of each host is
  the check. Switch the URL to `26.11` once clan publishes it.
- **Caelestia** → `v2.6.0` (cli 1.1.4 comes in through its lock). Still not
  following our nixpkgs: its own lock keeps its Qt6/quickshell cached.
- **`nixpkgs-unstable` is NOT moved.** Tailscale, traefik, jellyfin, immich and
  friends deliberately track it; bumping it would widen the blast radius
  (and bump tailscale) for no gain to this goal.
- **`system.stateVersion` stays `26.05`** everywhere. It is not a channel knob.
- **Workarounds that exist only because 26.05 lacked something** are dropped
  in the same change; ones that merely prefer unstable stay.

## Steps

- [x] Commit the pending slop-update pins and partial lock refresh separately
      (`61fe409`, `abbc614`).
- [ ] `flake.nix`: the four release-line inputs above, Caelestia `v2.6.0`,
      and fix comments that name 26.05 as a current fact.
- [ ] Re-lock only those inputs:
      `nix flake update nixpkgs nix-darwin home-manager simple-nixos-mailserver caelestia`.
- [ ] Drop 26.05-only workarounds:
  - [ ] `desktop.nix`: Vencord back on (26.11 ships 1.15.20; the crash was fixed in 1.15.16).
  - [ ] `secretspec.nix`: `pkgs.secretspec` (26.11 ships 0.21.1, `bw://` since 0.18).
  - [ ] `microsoft-edge.nix`: broker from `pkgs` (26.11 ships 3.0.2).
  - [ ] `shell.nix`: drop the fzf nushell guard (26.11 ships fzf 0.75 ≥ 0.73).
  - [ ] `mac-app-util`: follow `nixpkgs` (26.11 ships sbcl 2.6.9 ≥ 2.6.6).
- [ ] Fix whatever 26.11 / HM 26.11 / Hyprland 0.57 breaks, found by building z14:
  - [x] nixos-mailserver dropped the `nixosModule` alias → `nixosModules.default`.
  - [x] Scripted stage 1 removed: `boot.initrd.verbose` gone. **Every host now
        boots a systemd initrd** (z14: LUKS root). First reboot is the real test.
  - [x] `greetd.tuigreet` → top-level `tuigreet`.
  - [x] `minio-client` marked insecure (abandoned) → rclone (user's pick); also
        dropped from `~/git/bedag-setup/home-manager/tools.nix` (local commit
        `5c92b4d` there, not pushed).
  - [x] zulu8 links gtk2 (broken) → `zulu8.override { gtkSupport = false; }`
        for Prism (user's pick).
  - [x] slskd `settings.global` → `transfers` (module renames it, warning).
  - [x] Deprecation warnings: `pkgs.system`, `stdenv.isLinux`.
  - [x] `apkmirror` path input re-locked (lock hash no longer matched the
        local dir; only `PLAN.md` changed). 206-dev couldn't deploy without it.
  - [x] `gcr` alias removed → `gcr_3` (same 3.41.2); HM rofi `font`/`extraConfig`
        → `settings`.
  - [x] 201: 26.11 ships the `cliproxyapi` module (identical to unstable's) →
        drop the unstable import + docs workaround; package from stable (8.1.23,
        newer than the unstable pin's 8.1.12).
  - [x] 201: **crowdsec module rewritten.** `localConfig.*` → `settings.*`,
        `settings.general` → `settings.config`, credentials under
        `settings.config.api.*`. `data_dir` pinned to the old
        `/var/lib/crowdsec/state` (new default `/var/lib/crowdsec/data` would
        start an empty DB, losing the firewall-bouncer and machine
        registrations). `console.yaml` is now rewritten from
        `settings.console.configuration` on activation → set to 201's enrolled
        values. Dropped: console.yaml seed and the update-hub `ExecStartPost`
        override (upstream now runs it privileged). dns-online ordering added to
        the new `crowdsec-setup.service`.
  - [x] ext-mail: mailserver dropped `localDnsResolver` (was kresd) and now
        asserts a resolver → `services.kresd.enable = true` (identical).
  - [x] 203: avahi `publish.*` and samba `securityType` renames (drv unchanged).
- [ ] Follow-up, not blocking: HM 26.11 deprecates `programs.ssh.matchBlocks`
      in favour of `programs.ssh.settings` (warnings only). Touches every ssh
      path incl. the work proxy blocks, so it gets its own change.
- [ ] Follow-up, user's call: **205-builder OOMs on big C++ builds.** 30 cores,
      15 GB RAM, `cores = 0` → one job runs 30 `cc1plus` at once; quickshell
      0.3.2's Qt PCH compile was OOM-killed (234 kernel OOM kills in 2 h on
      2026-12-16). Unblocked by a one-off `nix build --cores 8` on 205. Durable
      fix: cap `nix.settings.cores` on 205 (≈8).
- [ ] Watch after deploy: paperless-ngx 3.0 on 201 (major; module migrates and
      generates the secret key, sqlite so no DBENGINE change), slskd 0.25 on 203,
      ACME certs reissued as ec384 (new default; no TLSA records pin them).
- [x] Check Caelestia 2.6.0 still knows every `programs.caelestia.settings`
      key we set (`_shell.nix`) — it does — and `Hyprland --verify-config` on the
      generated config with 0.57.2.
- [ ] Commit to `main`.
- [ ] Roll out (see below), ticking each host.

## Rollout

Desktops can't be switched by the agent (no passwordless sudo on z14; blac and
the Mac rebuild locally). Servers go through `deploy`.

| Host | How | Who |
|---|---|---|
| z14 | agent builds `.#z14`; `sudo nixos-rebuild switch --flake ~/git/nixconfig#z14`, then log out/in so Hyprland 0.57 actually runs | user |
| 206-dev | `deploy 206-dev` (server canary) | agent |
| 205-builder | `deploy 205` | agent |
| 203-media | `deploy 203` | agent |
| ext-mail | `deploy ext-mail` (public IP, not tailnet) | agent |
| observability | `deploy observability --hostname 89.167.83.90` + rescue ssh opts | agent |
| 201-mono | `deploy 201`, last, watched | agent |
| blac | on blac: `sudo nixos-rebuild switch --flake ~/git/nixconfig#blac --impure` (needs the commit in blac's checkout; it reads its own `/etc/nixos/hardware-configuration.nix`, so it can't be built from z14) | user |
| Mac | — sold; not part of this rollout (still in the registry) | — |

**tailscaled restarts on every server deploy.** In 26.11 its unit has
`stopIfChanged = false` and a `path` built from 26.11 packages, so the channel
change alone rewrites the unit. Restarting tailscaled mid-activation over the
tailnet has rolled back 203 and half-activated observability before
(`nixconfig-ops`). So each server first gets `deploy <host> --dry-activate` to
see what would restart. ext-mail and observability have public, non-tailnet
paths. 201/203/205/206 are reachable only over the tailnet unless on the home
LAN (`--hostname 192.168.x.y`), so if tailscaled is in the restart list there
and nobody is at home, those wait for a LAN session.

**Used: LAN jump through blac.** blac sits on the home LAN (192.168.1.179) and
takes Tailscale SSH, so a deploy from z14 reaches the LAN hosts through it and
never rides the target's own tailscaled:

    NIX_CONFIG='max-jobs = 0' deploy <host> --hostname 192.168.3.<x> \
      --ssh-opts "-o ConnectTimeout=10 -o IdentitiesOnly=no \
        -o ProxyJump=phonkd@100.64.0.13 -i /home/phonkd/.ssh/id_ed25519_priv"

LAN addresses: 201 → 192.168.3.201, 203 → 192.168.1.203, 205 → 192.168.3.205,
206 → 192.168.3.206. `max-jobs = 0` keeps compiles off the laptop.

- [x] 206-dev — deployed 2026-12-16 via the jump; `running`, no failed units,
      tailnet back.
- [x] 205-builder — via the jump; `running`, no failed units.
- [x] ext-mail — over its public IP on :5432 (port 22 is closed there);
      postfix, dovecot, kresd, synapse, postgres (17.11 → 17.12) all active.
- [x] observability — public IP :5432; headscale, grafana, loki, mimir, alloy
      active; tailnet peers reachable afterwards.
- [x] 203-media — third attempt. 26.11 ships **Sonarr 5, Radarr 7, Prowlarr 3**
      (majors) and Lidarr 3.1.6. They reject our `allowedHosts = "0.0.0.0"`
      (now stripped as a bind address) and also reject empty ("required unless
      auth is Enabled"); Lidarr 3.1.6 now requires one too. The `*-config` units
      failed, deploy-rs rolled back — **after** the new versions had migrated
      their DBs and 26.11's redis had written RDB v15, so the rolled-back 26.05
      generation ran degraded (Sonarr/Lidarr "no such column", redis-immich and
      redis-affine unable to load). Fixed forward: each app's own domain as
      Allowed Hosts (`54ffc64`, `70f00ab`). Now `running`, no failed units, no
      schema errors. Scheduled pre-upgrade backups from 2026-12-15 16:52 exist
      in `/var/lib/nixflix/<app>/Backups/scheduled/`. Lesson: activation
      failure + rollback is not free when a service migrates state on start.
- [x] 201-mono — via the jump, last. Pre-deploy SQLite snapshots of paperless
      and crowdsec in `/var/lib/pre-26.11-backup/` (root-only). crowdsec kept
      its DB: firewall-bouncer and machine registrations valid, console sharing
      as enrolled. paperless-ngx migrated to v3.5.1. Traefik serves (homepage,
      vaultwarden, paperless→authelia, grafana, immich).
- [x] Phase 2: Lua port landed on main (`c39bf43`, subagent, branch
      `hyprland-lua`). `--verify-config` clean for z14 and blac; hy3 calls
      checked against hy3 0.57.0's source with a stub (verify never loads
      plugins).
- [ ] z14 — closure pre-built on blac; user switches, then logs out at once
      (a still-running 0.55 compositor gets reloaded with no hyprland.conf).
      Check `hyprctl plugin list`, `hyprctl binds | grep -c hy3`, lid, blur
      rule, matugen recolour, Monique profile apply, whichkey overlay.
- [ ] blac — 26.11 closure pre-built **on blac** (`4rwrdyk…`, from main
      `02e3518`), its generated hyprland.lua verifies `config ok` with blac's
      real monitors.lua. blac's checkout is level with origin/main. User
      switches with `nixos-rebuild switch --flake ~/git/nixconfig#blac
      --impure --option builders ''`, then logs out at once.

**Found on the way, not caused by this migration — fixed separately:**
- [x] 203's jellyfin, sabnzbd, seerr and the *arr apps listened on 127.0.0.1
      only, so traefik on 201 got 502 (`jellyfin.w.phonkd.net`: all 580
      requests in the 42 h before the rollout). Cause: nixflix 4.0 (#364)
      moved every web UI's default bind to 127.0.0.1; our lock crossed it in
      `1d3145a` (2026-12-14). Fixed with each app's own nixflix option, no
      input bump (`5ca95f2`, subagent, branch `jellyfin-bind`), deployed
      2026-12-16. The *arrs go through `settings.server.bindAddress` (env
      var), not `hostConfig.bindAddress`: nixflix's wait-for-api / *-config
      units curl `http://<hostConfig.bindAddress>`, and `Host: 0.0.0.0` is a
      400 under Allowed Hosts — a first deploy that way rolled back cleanly.
      Exposure unchanged: 203's nftables still admits only 192.168.3.201
      (checked from the LAN, the tailnet and 205: dropped). Upstream bug
      filed with a fix: nixflix#465 (the same curl breaks anyone on #456's
      `openFirewall` default; its VM test fails on nixflix main, passes with
      the fix). The env-var bind is marked as a workaround in arr-slime.nix,
      to drop once #465 is in our lock.
- [x] 205 advertised `kvm` and `nixos-test` without `/dev/kvm` (Proxmox VM
      without nested virtualisation), so VM tests sent to it ran under TCG and
      timed out. Fixed 2026-12-16: user set CPU type `host` in Proxmox (nested
      was already `Y` for kvm_intel on oldblac) and rebooted. `/dev/kvm` and
      the vmx flag are present now; a VM test runs at KVM speed (Radarr's DB
      migration at ~30 s instead of ~174 s) and fails only on the bug it tests.
      Side effect: 205 now has **15 vCPUs instead of 30** (Proxmox `cores: 15`,
      one socket). The 6-core/4-job cap is unchanged — RAM, not CPU, was the
      OOM constraint. `nix-daemon` being `inactive` there after the reboot was
      normal: it's socket-activated, not enabled.
- [x] 205-builder OOM-killed big C++ builds (78 kills, quickshell 0.3.2 alone
      ~14.7 GB in 32 cc1plus with `cores = 0`). Now `cores = 6`,
      `max-jobs = 4`, zram on; clients' `buildMachines` maxJobs 8→4
      (aarch64 4→2), since 205's own max-jobs doesn't cap offloaded builds
      (`d9e49e1`, subagent, branch `builder-oom`). Deployed 2026-12-16;
      quickshell `--rebuild` on 205: ~6 min, ≤6 cc1plus, 0 new OOM kills,
      deterministic. Clients pick up the new maxJobs on their next rebuild.

**Monique (upstream gap, from the Lua port):** 0.8.3 and upstream main still
send hyprlang `dispatch moveworkspacetomonitor` and `keyword windowrulev2` for
its popup; 0.57 rejects both. Monitor layouts work (it writes `monitors.lua`
and reloads, given the default `hypr_config_format` "both"); workspace moves
off a disabled monitor and the popup's rules don't.

## Open decisions

- **HM release-26.11 vs master.** Picked release-26.11 to match the channel.
  Alternative: stay on master (27.05) as before; same mismatch distance as today.
- **clan 26.05 branch on 26.11 nixpkgs** (user picked this over waiting or
  moving clan to `main`).

## Risks / back-out

- Eval breakage from removed/renamed options: surfaces at build time, nothing
  activates. Fix forward.
- Hyprland 0.57 config grammar: checked with `--verify-config` before the
  z14 switch. hy3 and Hyprland come from one nixpkgs, so the plugin ABI pairing
  holds by construction (`hyprctl plugin list` after login).
- Back out a host: previous generation (`nixos-rebuild switch --rollback`, or
  boot menu); servers auto-roll back on lost connectivity. Back out the
  change: revert the commit and redeploy.
