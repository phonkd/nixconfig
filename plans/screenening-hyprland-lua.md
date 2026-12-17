# Restore screenening workspace moves

**Repos:** `phonkd/screenening`, `phonkd/nixconfig` · **Status:** done

- Detect the running Hyprland config provider and use its native workspace
  dispatcher. Preserve the legacy dispatcher for Hyprlang sessions and report
  Hyprland's error if a move fails.
- Test both dispatcher paths and verify the Lua path on z14.
- Publish the screenening fix, update the flake pin, and roll out on z14.

Published as `c5deb12` and pinned in `flake.lock`. The Nix package and all nine
tests passed with this repo's inputs. On z14, the tool applied the dock profile
on Hyprland 0.57.2, moving workspace 4 from `eDP-1` to `DP-9`. The fixed build
is in the z14 user's Nix profile; the system switch requires sudo
authentication. The next desktop rebuild will install the pinned version
system-wide.
