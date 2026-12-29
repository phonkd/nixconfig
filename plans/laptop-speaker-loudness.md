# Z14 speaker tuning and loudness

**Status:** in progress — waiting for the UMIK-2 to reconnect. The October volume-control proposal is deferred.

**Where:** `nixconfig` (this plan), `~/work/tries/dsp/` (measurements and presets),
`~/.local/share/easyeffects/` (local audition). No NixOS changes for this pass.

## Goal

Keep the full sound at low listening levels, reduce harshness and avoid driving
the small speakers into distortion. First tune the built-in speakers at the
normal listening position. Keep one visible volume control, the existing output
switcher and separate headphone, Bluetooth and Sonos settings.

## What the earlier sessions established

- **16 September 2026.** The prompts in `~/.claude/history.jsonl` cover the
  Z14 preset (`5aff5e22`), poor built-in mic quality (`44331a4f`) and speaker-only
  routing (`6f88f915`). The mic prompt has no surviving tuning results. The
  detailed records are `~/work/tries/laptop-speakers/{LOUDNESS,CLAUDE-EDITION}.md`.
- **Gain placement.** Spotify's slider changes the signal **before** EasyEffects;
  the hardware volume acts **after** it. With pink noise, the old preset's
  **digital** 40–160 Hz / 800–3000 Hz ratio was 3.39, 6.20 and 6.20 at 100%,
  50% and 25% pre-effects volume. These were monitor measurements. Spotify
  resets per-stream volume at track changes.
- **Correction to the October plan** (`f447a0cd`). Band 1's 500 Hz split is
  disabled. The active splits in the archived preset are 10 and 160 Hz.
  Band 0 is sub-10 Hz; band 2 compresses 10–160 Hz downward at −36 dB, 100:1.
  As the input falls, it attenuates the boosted bass less. This explains why
  quiet sources sound fuller. `dd1fec9` retired Alt+M and `monitor.channel-volumes`:
  a hidden second fader could leave audio silent with a normal-looking OSD.
- **September → December.** The archived `z14.json` had a +25.19 dB bell at
  81.83 Hz. The September revision neutralised band 0, softened the knees,
  added lookahead and lowered band 3's threshold to −30 dB. The installed
  files with those names have since changed. Use the actual December baseline
  `~/work/tries/dsp/presets/z14-dynamic.json`, identical to the installed copy
  (SHA-256 prefix `3159224e8f44`).
- **1 December.** `measurements/{unity-verified,baseline-verified,final-mid,final-high}-response.json`
  came from a **Fifine** USB mic. At 35% hardware, 0.1 sweep amplitude and
  0.75 stream gain, the 100–200 Hz band averaged about −23 dB raw and −18 dB
  with `z14-dynamic`, relative to 500–2000 Hz. Treat these as historical
  comparisons; do not invert that curve into EQ.

## UMIK-2 session · 29 December 2026

1. [x] Confirmed the attached **miniDSP UMIK-2, S/N 811-1254**. PipeWire
   advertises `alsa_input.usb-miniDSP_UMIK-2_00000-00.analog-stereo` at 48 kHz,
   0 dB, unmuted. Select it explicitly: the default is the internal mic.
   Output is `alsa_output.pci-0000_63_00.6.analog-stereo`, port
   `analog-output-speaker`. The 3.5 mm jack shares that node.
2. [x] Retrieved both [miniDSP files](https://www.minidsp.com/products/acoustic-measurement/umik-2)
   and checked `SERNO: 8111254` in each. Both files in
   `~/work/tries/dsp/calibration/` have 615 points from 10.054 to 20016.816 Hz.
   Use `8111254.txt` when aimed at the laptop or `8111254_90deg.txt` when
   upright. Keep the capsule at ear height, centred at the listening position,
   with desk and lid angle fixed.
3. [ ] **Recheck before playback.** After the restart the UMIK-2 disappeared
   from USB and the default output switched to Bluetooth. No sweeps ran.
   Require the exact UMIK-2 source, pause other playback and verify that
   EasyEffects feeds the internal speaker port. Save the current route, volume,
   bypass and preset for restoration. The Speakers autoload is
   `z14-dynamic`: EQ (−19 dB, +21.34 dB at 81.83 Hz, +15.73 at 90.55 Hz) →
   multiband (additional split at 4 kHz, −44 dB, 4:1; +18 dB wet) →
   crystalizer → true-peak limiter (−1 dB). Keep those files as the fallback.
4. [ ] Use `~/work/tries/dsp/measure.py` with `--mic-source` and a low pilot.
   Measure left/right separately with `empty` and `z14-dynamic` at matched
   settings. Record pre/post monitors to verify routing and levels. Reject
   clipping, weak sync, low signal-to-noise or inconsistent repeats. Keep raw
   WAVs temporary and local. The script's plots are uncalibrated: subtract the
   mic response interpolated in log frequency from the mic trace only, then
   normalise to 500–2000 Hz. Report relative dB, without claiming absolute SPL.
5. [ ] Make a separate `z14-umik2` preset. Address broad repeatable deviations
   shared by both channels. Avoid boosting nulls or extending bass below the
   measured useful range. Preserve headroom and the final limiter. Recheck
   against the baseline at two input levels with the mic fixed. A sweep through
   dynamics describes that stimulus and level only.
6. [ ] Restore volume and initial runtime state. Keep the Speakers autoload
   unchanged pending listening feedback. To undo an audition, load
   `z14-dynamic` again. Leave all other routes and the default mic alone.

## Deferred: one volume control before the effects

The October design (`3bdea9b`) aimed to make Super+M, the media keys and the
OSD drive pre-effects gain. A new EQ preset alone cannot move the system fader.

```text
app → Laptop Speakers (default sink, visible pre-effects volume)
    → EQ → [volume-dependent shelves] → multiband → limiter
    → real ALSA speaker port at a calibrated safe level
```

1. **Prove gain placement.** Use a temporary PipeWire filter-chain with a
   compressor. Compare its monitor's bass/mid ratio with identical pink noise
   at two virtual volumes. Check whether the capture adapter scales before
   the filters. If it scales afterwards, consider an explicit gain node.
2. **Speaker-only chain.** If the test works, scope a
   `libpipewire-module-filter-chain` sink to Z14 in `services.pipewire.extraConfig`.
   Port the verified preset with LSP LV2 EQ, multiband and limiter. A/B the
   crystalizer separately: it has no direct LSP counterpart. Check latency.
   Avoid double processing by EasyEffects, which Z14 launches from the desktop
   session (`modules/hosts/z14.nix`, `9b1d5fc`).
3. **Routing and rollback.** A fixed `target.object` alone cannot distinguish
   the speaker and headphone ports. Test jack changes, output switching,
   restart and loss of the virtual sink. The real sink must fall back at a
   safe level. Never pin it to maximum. Retain the working EasyEffects preset
   and roll back the host option if routing fails.
4. **Optional later work.** Compare level-dependent compression with a true
   volume-dependent loudness curve (LSP Loudness Compensator or shelves).
   Explore native controls first. A watcher, custom unit or tuning app needs
   a separate decision before implementation.
