# Hyprland which-key overlay

**Repo(s):** nixconfig   **Status:** in-progress

## Goal
Run hypr-whichkey persistently on Hyprland. Holding Alt+? shows Alt-only shortcuts and holding Win+? shows Win-only shortcuts; releasing the shortcut key hides the overlay. On the configured Swiss keyboard, ? is Shift+apostrophe (the key immediately right of 0).

## Approach
Pin the trialed upstream hypr-whichkey source and run its QML with the Quickshell input already supplied by Caelestia. Add a self-gated Home Manager module, imported with the other NixOS GUI home modules. Make the minimal QML adjustment needed to include Alt-only as well as Super-only bindings, and configure non-consuming hold/release Hyprland bindings.

## Steps
1. Add the pinned source, driver, overlay adjustment, and keybindings in a home module.
2. Parse-check the Nix files and inspect the final diff.
3. Remove the temporary trial, commit without pushing, and rebuild z14 locally.
4. Verify the running overlay and both modifier filters through Hyprland's live state.

## Open decisions
Keep upstream's hold-Super behavior in addition to the two requested hold-to-show chords. The alternative is to expose only Alt+? and Win+?, but retaining the trialed behavior is less surprising.

## Risks / rollout
The change is confined to the GUI session and does not alter existing shortcut dispatchers. Back out by removing the module import and rebuilding z14. The unrelated existing flake.lock modification must remain untouched.
