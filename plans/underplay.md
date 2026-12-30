# Underplay on NixOS desktops

**Repo:** nixconfig · **Status:** done

## Goal

Make Underplay available in the app launcher and on the command line for
`phonkd` on z14 and blac.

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
The command and desktop launcher both resolve to 0.3.26. Playback continued
in the existing process. `blac` was offline, so only its configuration was
verified. Check its launcher after the next rebuild.

## Rollout

Local `nixos-rebuild switch --impure` reads the desktop's hardware configuration
and Forgejo's latest stable release. When the release is newer than the lock,
Nix fetches the exact Git commit recorded by the release workflow. Only
Underplay follows releases. Nix normally caches the lookup for one hour;
add `--refresh` to check again immediately. Reopen Underplay after switching
to load the new binary. A running player can finish playback first.

With `UNDERPLAY_PINNED=1`, both configurations selected the locked 0.3.24
package. It includes AutoEq and the fullscreen lyrics transition. Named
profiles require 0.3.26 or later.

For a rebuild without a Forgejo release lookup, use
`sudo UNDERPLAY_PINNED=1 nixos-rebuild switch --flake .#z14 --impure`
(substitute `blac` on the other desktop). The locked source needs to be
available in the Nix store when offline.
