# Z14 speaker tuning and loudness

**Status:** done — measured and installed `z14-umik2-listening` on 31 December 2026.
`z14-dynamic` remains active and set to autoload pending a listening comparison.
The October volume-control proposal is deferred.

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

## UMIK-2 session · 29–31 December 2026

1. [x] Confirmed the attached **miniDSP UMIK-2, S/N 811-1254**. PipeWire
   advertises `alsa_input.usb-miniDSP_UMIK-2_00000-00.analog-stereo` at 48 kHz,
   0 dB, unmuted. Select it explicitly: the default is the internal mic.
   Output is `alsa_output.pci-0000_63_00.6.analog-stereo`, port
   `analog-output-speaker`. The 3.5 mm jack shares that node.
2. [x] Retrieved both [miniDSP files](https://www.minidsp.com/products/acoustic-measurement/umik-2)
   and checked `SERNO: 8111254` in each. Both files in
   `~/work/tries/dsp/calibration/` have 615 points from 10.054 to 20016.816 Hz.
   Used `8111254.txt` (0°) assuming the mic faced the laptop. The same
   correction cancels in differences between presets at a fixed position.
3. [x] On 31 December the mic reconnected. Verified the internal speaker port,
   no other playback, and EasyEffects with bypass off. Used
   `~/work/tries/dsp/measure.py` with the explicit UMIK-2 source, playback to
   `easyeffects_sink`, and monitors before and after processing. Rejected the
   quiet 25% pilot because the sync markers were too weak.
4. [x] Recorded separate 4 s logarithmic sweeps per channel, 55 Hz–17 kHz,
   45% hardware, stream gain 1.0. Ran `empty` at amplitude 0.12, then compared
   `z14-dynamic` and `z14-umik2` at 0.12 and 0.24, repeating 0.24 in reverse
   order. All seven accepted runs passed the sync and clipping checks.
5. [x] Applied the factory response to the mic traces only: interpolate on a
   log-frequency axis, apply the same Gaussian smoothing as `measure.py`
   (σ = 1/6 octave), subtract in dB and reference each channel to its
   500 Hz–2 kHz mean. Kept the response data and removed the temporary WAVs.
6. [x] Installed `~/.local/share/easyeffects/output/z14-umik2.json` and saved
   an identical copy in `~/work/tries/dsp/presets/`. Restored `z14-dynamic`
   and the original 100% hardware setting. Autoload and default mic unchanged.

### First measurement position

The photo supplied after the sweeps shows the mic aimed toward the laptop,
with its tip low over the palm rest near the space bar. If the sweeps used
that position, the close, off-axis sound and desk reflections may differ
substantially from the sound at the listener's ears, especially in the treble.
Changing calibration files cannot correct for placement. The A/B differences
still describe that position, and the digital peak measurements are independent
of the mic.

### First preset and results

The old +21.34 dB at 81.83 Hz and +15.73 dB at 90.55 Hz consumed headroom
where the measured fundamental was weak. Removed the boosts below 100 Hz.
The new linked EQ bells are **Hz / gain in dB / Q**:

```text
126 / +2 / 4.36     170 / +8 / 2.6      255 / +6.5 / 2.6    345 / +2 / 3.2
570 / −3 / 3.2      1680 / −0.65 / 4.36 3211 / +3.5 / 4.36  4800 / +3 / 3.2
7250 / +6 / 4.36    9500 / +6 / 4.36
```

Raised the 4 kHz compressor band's threshold from −44 to −42 dB. Kept the
−19 dB input pad, multiband +18 dB wet gain, crystalizer and final −1 dB
true-peak limiter. The table averages left and right in dB. Positive numbers
mean more energy relative to the midrange with `z14-umik2`.

| Band | 0.12 input | 0.24 input, two-run mean |
| --- | ---: | ---: |
| 200–250 Hz | +4.3 dB | +4.5 dB |
| 250–350 Hz | +4.9 dB | +4.7 dB |
| 500–700 Hz | −1.1 dB | −1.0 dB |
| 2.8–3.5 kHz | −0.9 dB | −0.9 dB |
| 4.2–5.3 kHz | +2.0 dB | +2.2 dB |

The 250–350 Hz shift repeated at +4.67 and +4.64 dB. Post-effects sample
peaks at 0.24 fell from −1.00 to −3.27 dBFS. These are sweep results at one
position; the bass below 160 Hz was too noisy to use for fine tuning. Music
and higher hardware levels still need a listening check.

**Data:** `~/work/tries/dsp/measurements/2026-12-31-umik2/` contains the
calibrated response JSONs, `uncalibrated/` and `z14-umik2-comparison.png`.
For an A/B at a comfortable speaker volume, use `easyeffects -l z14-umik2`
and `easyeffects -l z14-dynamic`. Keep headphones off the speaker preset.

## Raised tripod · 31 December 2026

The second photo shows the laptop on the floor and the mic raised farther
away, closer to the usual listening position. Used the same 0° file. With
`z14-umik2` at 45% and 0.24 input, 5–8 kHz measured **5.3 dB higher** than
in the first setup. The supporting surface and reflections may also differ.
Keep the treble EQ unchanged until checking more than one listening position.

- Switched from `performance` to `power-saver` (`quiet`). Both ASUS fan
  readings were 0 RPM at each retake. Discarded the two interrupted takes
  and excluded two more with weak sync. Removed temporary recordings.
- Kept nine stereo runs: each preset twice at 45% hardware / 0.24 input
  and once at 56% / 0.12. The higher hardware setting improved sync for the
  quieter source. Compare presets within each pair of settings. The smallest
  sweep margin over the recorded lead-in was 23.4 dB across the four bands
  checked (200–350, 500–2000, 2000–3500 and 5000–8000 Hz).
- `z14-umik2-listening` changes just two linked EQ bells from `z14-umik2`:
  **1320 Hz, −1.6 dB, Q 2.6** and **2220 Hz, +1.5 dB, Q 2.3**. This reduces
  the peak and partly fills the dip in the vocal range. The limiter is unchanged.

Mean relative dB at 45%, using the same calibration and reference as above:

| Band | `z14-dynamic` | `z14-umik2` | `z14-umik2-listening` |
| --- | ---: | ---: | ---: |
| 250–350 Hz | −6.77 | −2.16 | −1.90 |
| 1.2–1.45 kHz | +1.99 | +2.52 | +1.85 |
| 2–2.5 kHz | −5.72 | −5.66 | −4.16 |
| 5–8 kHz | −13.00 | −10.99 | −10.66 |

The new preset's two 45% runs differed by a median 0.05 dB over 200 Hz–8 kHz.
The post-effects sample peak was −3.27 dBFS. These figures describe the test
sweeps. They do not establish a listening preference or a safe maximum volume.

**Data:** `~/work/tries/dsp/measurements/2026-12-31-listening/` holds the
calibrated and uncalibrated responses and `z14-listening-comparison.png`.
The preset is installed locally and copied to `~/work/tries/dsp/presets/`.
Restored `performance`, the original 100% volume and `z14-dynamic`. Lower
volume before auditioning `easyeffects -l z14-umik2-listening` on speakers.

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
