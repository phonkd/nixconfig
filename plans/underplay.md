# yuhtube (Underplay) on NixOS desktops

**Repo:** nixconfig · **Status:** Desktop packaging complete; temporary discovery is single-user only.

## Goal

Make yuhtube available in the app launcher and on the command line for
`phonkd` on z14 and blac. The package and original `underplay` command keep
their names so existing launchers continue to work.

## Approach

- [x] Lock the Forgejo release as a non-flake input and import its `default.nix`
      with the desktop's `pkgs`. The package supplies the executable, desktop
      entry and icon.
- [x] Add it alongside Spotifast in the shared NixOS desktop package list.
- [x] Check the lock diff, parse the Nix files and verify the packaged launcher.
- [x] Follow the latest published stable release on local desktop rebuilds.
      Retain a locked baseline for pure evaluation and offline recovery.
- [x] Check both desktop package paths, build z14 and verify AutoEq and
      fullscreen lyrics without interrupting the active player.
- [x] Verify that both desktops pick up new stable releases without changing
      the lock: 0.3.25 added independent EQ switches and 0.3.26 added named
      profiles with optional headphone correction.

## Verified 2026-12-30

After refreshing Forgejo metadata, both `z14` and `blac` selected
[0.3.26](https://git.home.phonkd.net/phonkd/underplay/releases/tag/v0.3.26).
On `z14`, the system switch updated only `underplay` and `underplay-ui`.
The command and desktop launcher both resolved to 0.3.26. Playback continued
in the existing process. `blac` was offline, so only its configuration was
verified. Check its launcher after the next rebuild.

Both desktops subsequently selected
[0.3.27](https://git.home.phonkd.net/phonkd/underplay/releases/tag/v0.3.27)
without a lock change. This release introduced the `yuhtube` launcher, recovery
when Next is interrupted and caching for upcoming songs. The z14 build
matched the preview. The active generation stayed on 0.3.26.

After Forgejo published
[0.3.28](https://git.home.phonkd.net/phonkd/underplay/releases/tag/v0.3.28)
(`dfd1fa0`), both desktop configurations selected it with `--impure --refresh`.
The lock stayed unchanged. The normal `z14` build matched the preview exactly.

On `z14`, the paused 0.3.25 process closed through MPRIS and released its
profile before 0.3.28 opened. The 13-song queue, selection, position and 27
cache entries carried over. Playback stayed stopped. The refreshed YouTube
Music Home page supplied 20 Song mixes in order.

Activated the verified build on `z14` as generation 220. Only `underplay` and
`underplay-ui` changed from generation 219 (0.3.26 → 0.3.28). The active
system and the saved system profile matched. Both `yuhtube` and `underplay`
on `PATH` resolved to 0.3.28. The installed desktop entry passed validation
and launches `yuhtube`. The running player and its backend stayed open through
the switch. `blac` was offline; only its package selection was verified.

## Verified 2026-12-31

Both desktops selected [yuhtube 0.3.29](https://git.home.phonkd.net/phonkd/underplay/releases/tag/v0.3.29)
(`fad3a59`) with `--impure --refresh` and an unchanged lock. This release
automatically prepares songs on screen and up to 20 Home mix starters.
The normal `z14` build matched the preview from the exact tagged commit.
Compared with generation 220, only `underplay` and `underplay-ui` changed.
`blac` was offline, so its running system could not be updated.

Activated generation 221 on `z14`. The active system and saved system
profile both matched the verified build. The `yuhtube` and `underplay`
commands and the validated desktop entry now point to 0.3.29. The open
0.3.28 player kept its 13-song queue, stopped position and 27 cached
tracks through the switch. It will load 0.3.29 on the next launch.

Both configurations then selected [yuhtube 0.3.30](https://git.home.phonkd.net/phonkd/underplay/releases/tag/v0.3.30)
(`2e8b4b4`) using `--impure --refresh` with no change to `flake.lock`.
The normal `z14` build matched the preview from the exact tag. Compared
with generation 221, the changes were confined to yuhtube, the Python
environment for local romanization and the Zen Hei font for Chinese,
Japanese and Korean lyrics. `blac` was offline during verification.

The local authorization prompt expired before `z14` switched to 0.3.30.
The system profile and active system remained on generation 221 (0.3.29).
The open 0.3.28 process stayed stopped at 76.125 seconds with 13 queue
entries and 27 cached songs. The 0.3.30 launchers and desktop entry passed
validation in the built package. The next observed generation on `z14` was
222 (0.3.31), with both the active system and the saved profile pointing to it.

## Temporary Music account discovery — INSECURE (single user only)

The desktop and Underplay Connect use the active Music account without
another Google login, a QR code or device approval. After one opt-in per
installation, each client reports the same SHA-256 digest of the normalized
Google email. The relay trusts that claim. **Anyone who can reach the relay
and guess the email or copy the digest can impersonate the account, see
devices and queue data, and control playback.** Device tokens identify
individual sessions but provide no proof of Google account ownership.

- [x] Keep this relay on the private tailnet (`206-dev`, TCP 39092), separate
      from the existing manual pairing tunnel on 39091. No public proxy,
      persistent account database, Google OAuth credentials or fallback from
      verified enrollment.
- [x] Applied Headscale policy `b7af94a` on `observability` on 2026-12-31.
      The entire tailnet can reach `100.64.0.21:39092` over TCP, including
      untagged clients, servers, agents and future enrollments. The INSECURE
      impersonation risk applies to all of them.
      The live filter on `206-dev` covered all 13 peers, up from three.
      Seven hosts reached the relay. Two previously blocked hosts (`201-mono`
      and `ext-mail`) registered test devices, discovered each other, exchanged
      an invitation and a request/reply, then revoked both registrations.
      The SSH policy was unchanged. Manual pairing on 39091 stayed blocked
      from `201-mono`. Windows and Android were checked against the live
      filter only.
- [x] Verified the desktop Music account lookup with the signed-in profile and
      a mock relay. With synthetic accounts, the Java and Qt clients agreed on
      the identifier, rediscovered each other after grant expiry, transferred
      both ways and disconnected through the live tailnet relay. Separate
      tests cover account switching, stale callbacks and sign-out.
- [x] Released [yuhtube 0.3.32](https://git.home.phonkd.net/phonkd/underplay/releases/tag/v0.3.32)
      (`49d09db`) and published signed
      [Underplay Connect 1.4.0](https://s3.phonkd.net/underplay/underplay-connect-1.4.0.mpp).
      Verified patching in both source orders on Music 9.35.54.
- [x] Published signed [Underplay Connect 1.4.1](https://s3.phonkd.net/underplay/underplay-connect-1.4.1.mpp).
      This fixes selecting the same phone again immediately after disconnect.
      Verified both patch orders and the public signature. The packaged Linux
      client and the Android session with simulated Music controls accepted a
      fresh invitation and discarded one delayed across disconnect.
- [x] Checked the 0.3.32 desktop picker with a test pairing and two synthetic
      Music accounts. Manual pairing survived launch and exit. Only after **Forget
      paired phone** and explicit opt-in did the matching phone appear.
      **Play here** sent one invitation. Disabling matching removed the
      registration and saved preference. The real pairing was left in place.
- [x] Tested the 1.4.1 extension in an Android 15 emulator with the Linux
      package and the installed Windows build under Wine. The actual Android
      foreground service used simulated Music controls. Process restart, account
      switching, both handoffs and a fresh invitation with the screen off
      passed. Incognito retired the old session. Opting out left no registrations
      on the isolated relay.
- [x] Verified the published Windows installer from Forgejo run 83 (SHA-256
      `2e8d97d41b0731e9eccfb4bf062cbed7e68408cb1689e0f3d1b3da653c4870e7`).
      The 0.3.30 upgrade under Wine retained the queue and settings. Four
      forced exits preserved offline replay. The device picker worked on
      a clean install and after explicitly forgetting a test pairing.
- [x] With discovery enabled and delayed, simulated Music pages, Linux and
      Windows under Wine buffered 22.42 seconds for each of five upcoming
      songs. Only the selected song played. Both clients skipped through all
      five without new navigations, first from memory and in a separate run
      from complete cached files. Relay restart and account switching left
      the playing song uninterrupted.
- [ ] Check Music's account preference, incognito and audio handoffs on a phone.
- [ ] **Before adding other users or exposing the relay publicly**, shut down
      the temporary relay and remove this mode. Remove the `dev-vm:39092`
      grant and update the tests in `modules/homelab/apps/headscale-policy.hujson`,
      then check and apply the policy on `observability`. Require verified
      Google enrollment or explicit device approval. Discard all unverified sessions.

To switch from manual pairing, choose **Stop sharing** or **Forget paired
phone** on desktop and **Forget computer** in Music. Keep Tailscale connected
and use the same Music account. Choose **Devices → Enable account matching**
on desktop and **Audio output → Enable INSECURE discovery** in Music. The
published add-on defaults to `100.64.0.21`; leave the HTTPS override blank.
Select an output explicitly. Disable matching on both devices to opt out.

On `206-dev` the Python process listens only on `127.0.0.1:39092`. A
foreground Tailscale Serve forward makes it reachable at `100.64.0.21:39092`.
Both run in the temporary `yuhtube` session on the `yuhtube-private` tmux
socket. They stop on reboot. There is no automatic boot service or firewall
change. To stop both, run `tmux -L yuhtube-private kill-session -t yuhtube`
on `206-dev`. The 39091 pairing forward stays active.
The Headscale access rule persists across reboots. Remove it when retiring the
relay or reusing port 39092 for another service.

To restart this temporary setup on `206-dev` with the deployed copy:

```sh
cd ~/.local/share/yuhtube-insecure
tmux -L yuhtube-private new-session -d -s yuhtube -n relay \
  -e DEVICE_RELAY_INSECURE=1 -e DEVICE_RELAY_ORIGIN=http://100.64.0.21:39092 \
  ./runtime/bin/python -I -B device_relay.py
tmux -L yuhtube-private new-window -d -t yuhtube -n tailnet \
  sudo -n tailscale serve --tcp=39092 tcp://127.0.0.1:39092
```

## Rollout

On 2026-12-31, the normal `--impure --refresh --no-write-lock-file` lookup
selected 0.3.32 on both `z14` and `blac`. The full `z14` build matched the
explicit `v0.3.32` build at the same nixconfig revision. Both `yuhtube` and
`underplay` resolved to the release and the desktop entry validated.
`flake.lock` was unchanged. `nix store diff-closures` against generation 222
reported only `underplay` and `underplay-ui` changing from 0.3.31 to 0.3.32.
Activation still needs administrator authentication on `z14`. `blac` was
offline. Until activation, `./result/bin/yuhtube` in the underplay checkout
starts the verified release. Close an existing player before launching it.

Local `nixos-rebuild switch --impure` reads the desktop's hardware configuration
and Forgejo's latest stable release. When the release is newer than the lock,
Nix fetches the exact Git commit recorded by the release workflow. Only
yuhtube follows releases. Nix normally caches the lookup for one hour;
add `--refresh` to check again immediately. Reopen yuhtube after switching
to load the new binary. A running player can finish playback first.

With `UNDERPLAY_PINNED=1`, both configurations selected the locked 0.3.24
package. It includes AutoEq and the fullscreen lyrics transition. Named
profiles require 0.3.26 or later.

For a rebuild without a Forgejo release lookup, use
`sudo UNDERPLAY_PINNED=1 nixos-rebuild switch --flake .#z14 --impure`
(substitute `blac` on the other desktop). The locked source needs to be
available in the Nix store when offline.
