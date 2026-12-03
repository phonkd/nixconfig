# Spotifast

**Repo(s):** nixconfig   **Status:** in-progress

## Goal

Add Spotifast to the shared Linux desktop package set for z14 and blac.

## Approach

Package the official x86_64 AppImage with `appimageTools.wrapType2`, including
its desktop entry, icon, PipeWire/ALSA support and the standard C++ runtime.
Both Linux desktops are x86_64.

The initial v0.12.0 source-flake build passed upstream Nix CI. For v0.17.3,
the source build's parallel Rust/LTO jobs repeatedly exhausted 205-builder's
15 GiB RAM, so the package now uses the official prebuilt release instead.

## Steps

- [x] Add Spotifast alongside Spotify in the existing desktop module.
- [x] Update to v0.17.3 using the official AppImage.
- [x] Build the wrapper and verify `spotifast --version` and an isolated GUI
      launch with OpenGL rendering.
- [ ] Activate on z14 with its native local rebuild; blac receives the package
      on its next local rebuild.

## Risks / rollout

The package uses Spotify's upstream binary rather than compiling and running
the Rust test suite. Remove the package definitions to roll back. Lossless
requires the optional Spotify Soloist player; the built-in librespot player is
limited to 320 kbps Vorbis.
