# DisplayLink 2 (dl2): an open driver for the z14 dock

**Repo(s):** `~/git/hardcore_benz` (git.home.phonkd.net/phonkd/hardcore_benz) for
the code and its NixOS module; `~/git/dl2` (local only) keeps the RE harness, the
Vino snapshot and the dev history; nixconfig for the z14 wiring
**Status:** in-progress

## Forgejo release (2026-12-28)

Published v0.1.0 with an x86_64 Linux binary and verified the anonymous
download and checksum. z14 builds from Forgejo at the same revision as before.
The service unit is identical. Activation awaits local sudo authentication;
z14 is outside the deploy CLI's host list. The research tree remains local.

## Goal

Replace DisplayLinkManager (DLM) on z14 for the HP USB-C Universal Docking
Station (`17e9:601e`, DL-6xxx "Ridge", two HP 527pq at 2560x1440). DLM burns
110-150% CPU whenever anything on the dock screens moves, which is the laptop's
main heat source. Capping it with `CPUQuota` made the screens lag (reverted in
`00e6e10`). dl2 should drive the same screens for clearly less CPU, without lag,
and be measurable and tunable where DLM is a black box.

## Approach

- **Base: Vino** (github.com/FireBurn/Vino, GPL-2.0), a Rust kernel DRM driver
  for DL3 docks: USB transport, HDCP 2.2 authentication, encrypted control plane,
  EDID, mode setting, cursor, strip/record framing and entropy coder. Its author
  withheld two parts after Synaptics' patent threats: the block transform and the
  selection of changed strips.
- **Transform: recovered from DLM 6.2.0** with REA/Ghidra and checked
  bit-exact by calling DLM's own routine natively against the reimplementation
  on random and edge-case blocks. The details live in the dl2 repo, not here.
- **Strip selection: written fresh.** evdi damage rects -> strips -> per-strip
  hash against what the dock last received -> Vino's buffer-debt rule (a changed
  strip is sent once per dock buffer, plus one).
- **Userspace daemon, not in-kernel.** Same shape as DLM (evdi connectors +
  libusb), so it swaps with `dlm.service` without a reboot. It needs no custom
  7.4-rc1 kernel, and a crash restarts a service rather than the machine.
  Userspace also allows AVX2 and normal profiling. Vino's protocol modules
  compile nearly verbatim against a small `kernel` shim crate; only the KMS glue
  (`drm_sink`, `vino.rs`) is rewritten against evdi and threads.
- **Where the CPU saving should come from** (to be proven in step 6): SIMD
  colour, transform and quantise; reuse of unchanged encoded strips; and an
  encode-rate policy that keeps small updates (typing, cursor) immediate while
  bounding how often a large region that changes on every frame (video in a
  browser) is re-encoded.

## Steps

1. [x] Find DLM's encoder and recover the block transform; verify it bit-exact
   against DLM's routine.
2. [x] `~/git/dl2`: kernel shim crate; port proto, crypto/HDCP/AKE, control
   plane, session, profile, video/haar; unit tests, including known-answer
   vectors taken from DLM's routine. Also ported: the runtime (activation,
   bracket, timeline, presence, stream, scanout) onto threads, a fresh strip
   selection, and the evdi daemon (`dl2`, `scripts/swap-test`).
3. [x] z14 dev permissions: udev `uaccess` for `17e9:*` and polkit for
   `dlm.service` (`aa6e752`). (evdi `initial_device_count` turned out
   unnecessary: dl2 reuses the cards attached to the dock.)
4. [x] Bring-up with DLM stopped: identity -> HDCP 2.2 AKE -> encrypted
   control -> EDID from both monitors. The HP dock puts its second
   DisplayPort on downstream port 2 while driving it as head 1 (confirmed
   from a usbmon capture of DLM); dl2 binds heads to ports by hot-plug.
5. [x] Video: both HP 527pq lit at 2560x1440@99.9 from dl2, confirmed by eye
   on 2026-12-14. Cursor is composited by Hyprland (evdi cannot map its
   cursor buffer, same as under DLM).
6. [ ] Measure dl2 against DLM on the same workload (process CPU, package power,
   delivered fps) and optimise. First numbers: the encoder costs a few
   percent; most of dl2's CPU is evdi's pixel grab (kernel copy) and
   re-hashing the grabbed rectangles.
7. [x] Published as `hardcore_benz` (2026-12-14, at the user's request; the
   README does not name the dock vendor's driver). The repo ships the package
   and `nixosModules.default`: evdi module, a udev rule that starts
   `hardcore_benz.service` when the dock appears (BindsTo its device unit, so
   unplugging stops it), daemon built against `boot.kernelPackages.evdi`.
   z14 imports it via lib/registry.nix and enables it in
   modules/hosts/z14.nix in place of DLM, with dev access (uaccess, polkit for
   `hardcore_benz.service`) moved there from the work module.
8. [ ] On z14 after the rebuild: replug the dock once (the udev tag only
   applies to a new event), check `journalctl -u hardcore_benz`, then test
   replug, suspend/resume and DPMS under the service.

## Open decisions

- **Userspace (chosen) vs Vino in-kernel.** The alternative is building FireBurn's
  `vino` kernel branch (7.4-rc1 plus ~65 patches) as a z14 boot specialisation:
  less porting, but an rc kernel on the work laptop, a sudo module reload or a
  reboot for every fix, and no SIMD in the encoder.
- **Publication.** Synaptics asserted GB2484736 and GB2485613 against Vino. The
  user chose to publish anyway, as `hardcore_benz`, with a fresh history and
  without `re/` (the harness against DLM's binary) or the Vino snapshot; those
  stay in `~/git/dl2`. This plan still leaves out codec details.

## Risks / rollout

- This Vino revision has not been run on a dock. Ridge protocol details may need
  debugging against the live dock.
- A failed authentication or control session can leave the dock needing a
  replug. The service restarts the daemon (3 s, at most 5 times a minute).
- Vino's DFU firmware flashing is not ported, and dl2 never writes dock firmware.
- Rollout: z14 runs hardcore_benz instead of DLM. Back out by removing
  `services.hardcore_benz.enable` and setting
  `noughty.work.displaylink.enable = true` in modules/hosts/z14.nix, then
  rebuilding (the DLM installer is still in the store).
