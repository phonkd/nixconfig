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

## Rollout

Local `nixos-rebuild switch --impure` reads the desktop's hardware configuration
and Forgejo's latest stable release. When the release is newer than the lock,
Nix fetches the exact Git commit recorded by the release workflow. Only
Underplay follows releases. Nix normally caches the lookup for one hour;
add `--refresh` to check again immediately. Reopen Underplay after switching
to load the new binary. A running player can finish playback first.

The locked package includes AutoEq and the fullscreen lyrics transition.
For a rebuild without a Forgejo release lookup, use
`sudo UNDERPLAY_PINNED=1 nixos-rebuild switch --flake .#z14 --impure`
(substitute `blac` on the other desktop). The locked source needs to be
available in the Nix store when offline.
