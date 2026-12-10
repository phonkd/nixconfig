# Hyprland which-key overlay

**Repo(s):** nixconfig   **Status:** done

## Goal
Run hypr-whichkey persistently on Hyprland. Holding Alt+' shows Alt-only shortcuts and holding Win+' shows Win-only shortcuts; releasing the apostrophe key hides the overlay. These two chords are the only ways to open the overlay explicitly.

## Approach
Pin the trialed upstream hypr-whichkey source and run its QML with the Quickshell input already supplied by Caelestia. Add a self-gated Home Manager module, imported with the other NixOS GUI home modules. Make the minimal QML adjustment needed to include Alt-only as well as Super-only bindings, and configure non-consuming hold/release Hyprland bindings.

## Steps
1. Add the pinned source, driver, overlay adjustment, and keybindings in a home module.
2. Parse-check the Nix files and inspect the final diff.
3. Remove the temporary trial, commit without pushing, and rebuild z14 locally.
4. Verify the running overlay and both modifier filters through Hyprland's live state.

## Risks / rollout
The change is confined to the GUI session and does not alter existing shortcut dispatchers. Back out by removing the module import and rebuilding z14. The unrelated existing flake.lock modification must remain untouched.
