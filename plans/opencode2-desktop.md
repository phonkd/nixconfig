# OpenCode 2 Desktop on z14 and blac

**Repo:** nixconfig · **Status:** done (configuration and staging)

## Goal

Give both NixOS desktops the current stable OpenCode GUI alongside the TUI,
using upstream binaries so neither machine compiles the app.

## Approach

Use Numtide's `opencode2-desktop` from the existing `llm-agents` input. It
packages the official Linux `.deb` and supplies a launcher. Keep Desktop and
the CLI on the same pin and use the existing Numtide cache.

## Steps

- [x] Refresh only `llm-agents`. Both OpenCode packages match stable 2.5.1.
- [x] Add Desktop to `gui-nixos`, parse the module and verify the launcher.
- [x] Stage both binaries on z14 and blac. Desktop reached its main window in
      a headless test on z14 and reported 2.5.1 as current.

## Rollout

Both desktops require interactive sudo for their local NixOS switches. Launcher
activation is part of the pending [26.11 rollout](nixos-26.11.md#rollout).
Until then, `nix run --inputs-from ~/git/nixconfig llm-agents#opencode2-desktop`
uses the same pin. Revert the package addition and pin change together to roll back.
