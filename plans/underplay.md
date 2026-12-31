# yuhtube (Underplay) on NixOS desktops

**Repo:** nixconfig · **Status:** done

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
validation in the built package. Activation is pending.

## Rollout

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
