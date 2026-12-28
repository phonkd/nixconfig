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

## Rollout

Use v0.3.11 or later. In v0.3.10 Chromium's compositor could occupy a full CPU
core after a catalog refresh, even with playback stopped.

Each desktop reads its own hardware configuration during a local
`nixos-rebuild switch --impure`. Revert the input, lock entry and package
reference to remove Underplay while keeping per-user settings and music.
