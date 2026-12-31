# Z14 speaker tuning and loudness

**Status:** done — `z14-dynamic-split` is the preferred preset and built-in
Speakers autoload as of 31 December 2026. Volume-aware DSP experiments now
live in `~/git/z14-audio/plans/`. There is no NixOS rollout in this change.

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

## Adaptive tuning · 31 December 2026

**Finding:** `z14-umik2-listening` put 160 Hz–4 kHz through one 10:1
compressor. A 254 Hz burst turned a simultaneous 1327 Hz tone down **9.2 dB**
at the digital output. Splitting the band at 440 Hz kept the tone steady.
The strong bass tone itself changed by just +0.2 dB at the mic in the repeat.

### Speaker measurements

- [x] Used the raised UMIK-2, 0° file and power saver. Fan 1 settled from
  5400 to 2100–2900 RPM; fan 2 read zero during testing. Rejected the weak
  45% `empty` sweep and kept the 54% sweep. Measured level tracking with
  separate steady tones to retain absolute gain between steps.
- [x] At fixed 54% hardware with `empty`, played 10 frequencies per speaker
  at three levels, then reversed the order (120 tones). Input peaks were
  0.08, 0.16, 0.32 up to 407 Hz and half those values above. The digital
  output matched the test signal sample for sample. Used chirps at both
  ends to fit the mic clock, a 240 ms Blackman-Harris window and the factory
  correction at each measured frequency. Required a 10 dB local noise
  margin in both runs and ≤1 dB repeat difference for fundamental tracking.

| Frequency | Mic change L / R for +12.04 dB input | Second harmonic L / R at highest step, dB relative to fundamental |
| --- | ---: | ---: |
| 202 Hz | +12.12 / +12.01 | unresolved |
| 254 Hz | +11.99 / +12.01 | unresolved |
| 316 Hz | +11.25 / +12.26 | −30.0 / −25.7 |
| 407 Hz | +11.36 / +12.01 | −40.7 / −34.5 |

The 122, 143 and 171 Hz steps failed the tracking checks. At 316 Hz the
fundamental was weak relative to nearby frequencies, which can inflate the
harmonic ratio. Avoid boosting that dip. The third harmonic at 407 Hz was
−41.3 / −44.2 dB. These in-room readings establish neither an isolated driver
distortion figure nor a safe maximum volume. No overload test was performed.

### Preset and validation

- [x] Installed `z14-adaptive` in EasyEffects and saved the identical JSON in
  `~/work/tries/dsp/presets/` (SHA-256 prefix `6dad2385a2bb`). Replaced the
  126 Hz boost with a 125 Hz high-pass. Linked bells: 186 Hz +7 dB Q 2.5,
  253 Hz +6.25 dB Q 2.6 and 345 Hz +1.25 dB Q 3.2. Kept the upper EQ,
  −19 dB input pad, +18 dB compressor wet gain, crystalizer and −1 dB
  true-peak limiter. Disabled unused pre-mix routes.
- The linked RMS detector uses `Max` in the three bands below 4 kHz:
  10–155 Hz at −37 dB, 5:1; 155–440 Hz at −31 dB, 6:1; 440 Hz–4 kHz
  at −29 dB, 3:1. With the same strong 254 Hz input, the left output
  fundamental held at −7.4 dBFS for in-phase, left-only and opposite-polarity
  bass. The earlier `Middle` detector missed much of the latter two.
- Chose 1.2 ms attack, 6 ms lookahead, 10 ms detector reactivity and 110 ms
  release for 155–440 Hz. On the same 225 Hz burst with noise, the slower
  prototype hit −1.0 dBFS; the final version peaked at −2.46 dBFS.
- [x] Tested synthetic tones and repeated noise with 500 ms bass bursts at
  40% hardware. Reordered and replayed a subset. Checked both markers,
  verified the digital inputs against the stimulus, discarded interrupted
  captures and excluded mic windows affected by transients. The table shows
  change during the burst relative to the same midrange signal beforehand.
  Mic rows average the valid trials in dB.

| Simultaneous signals | `z14-umik2-listening` | `z14-adaptive` |
| --- | ---: | ---: |
| 254 Hz + 1327 Hz tone, digital midrange | −9.2 dB | 0.0 dB |
| 225 Hz + noise, mic 850–3100 Hz | −7.5 dB | +0.1 dB |
| 287 Hz + noise, mic 850–3100 Hz | −6.5 dB | +0.1 dB |
| 374 Hz + noise, mic 850–3100 Hz | −3.3 dB | +0.1 dB |

On the quietest 254 Hz burst the mic measured **+1.0 dB** versus the previous
preset. Separate single-channel sweeps gave a different result: 250–350 Hz
relative to the midrange was **0.8 dB lower** at 0.12 input / 56% hardware
and **3.4 dB lower** at 0.24 / 45%. The stronger sweep's digital sample peak
fell from −3.27 to −6.59 dBFS. The new preset restrains strong bass more,
especially on one channel. Its detector follows the audio **before** the
hardware volume control. A listening test with familiar material is still
needed to judge the trade-off. No ML model was trained on this single setup.

- [x] Restored `z14-umik2-listening`, bypass off, both sinks at 100% unmuted,
  original speaker and internal mic defaults, and `performance`. Verified
  the Speakers autoload still points to `z14-dynamic`. Deleted temporary
  recordings and removed the duplicate test preset. No service or routing
  changes. Lower the speaker volume before trying `easyeffects -l z14-adaptive`.

**Data:** `~/work/tries/dsp/measurements/2026-12-31-adaptive/` contains
`speaker-steps.json`, `speaker-levels.json`, `bass-midrange.json`,
`envelopes.json`, `sweep-summary.json`, seven calibrated sweeps and their
`uncalibrated/` originals. See `z14-speaker-levels.png`,
`z14-adaptive-comparison.png` and `z14-adaptive-sweeps.png`. The original
capture names `fast*` refer to the final settings; `adaptive*` in the
raw metadata refers to the slower prototype. Use `analysis_preset` and
`preset_sha256` in the calibrated results to identify each version.

### Listening feedback · 31 December 2026

`z14-adaptive` sounded **thin but clean**. For `z14-adaptive-warm`, kept the
440 Hz split, high-pass, detectors, timing, ratios and limiter. Added 2 dB
makeup to 155–440 Hz and reduced wet gain from +18 to +16.5 dB. This gives
that band a nominal +0.5 dB and trims the rest by 1.5 dB. Compare at similar
vocal loudness. Both local preset copies have SHA-256 prefix `81228e4e9d5e`.

An offline LSP EQ and multiband test at 48 kHz gave 1.9–2.0 dB more 254 Hz
relative to 1327 Hz across the three input levels. The midrange tone changed
by less than 0.01 dB during the bursts. This check stopped before the
crystalizer and limiter. No speaker playback, mic capture or autoload changes
for this variant.

### Lower bass · 31 December 2026

The listener still prefers `z14-dynamic` for bass below 200 Hz. The warmer
variant targeted 155–440 Hz and retained the 125 Hz high-pass. For the next
comparison, `z14-dynamic-split` uses **the original `z14-dynamic` EQ**,
including the 66, 82, 91 and 126 Hz bells. It retains the 10–160 Hz band's
−36 dB threshold, 100:1 ratio and 50 ms release. A new 440 Hz split separates
the 160–440 Hz and 440 Hz–4 kHz compressors. Both retain the original 10:1
ratio and −30 dB threshold. The two bands below 440 Hz use `Max` and 6 ms
lookahead to contain peaks, including opposite-polarity bass. Disabled unused
pre-mix routes. The limiter, crystalizer and treble settings are unchanged.

Offline tests used the LSP stereo EQ, internal multiband compressor and
true-peak limiter at 48 kHz. They omit the crystalizer, speakers and room.

- Across 21 in-phase 66–126 Hz tests, sustained output was within 0.06 dB
  of `z14-dynamic`. Short decaying hits measured a median 2.0 dB lower over
  the first 200 ms. Listen for the difference in attack.
- A 254 Hz burst at 0.44 peak reduced a simultaneous 1327 Hz tone by 4.1 dB
  with `z14-dynamic` and less than 0.01 dB with `z14-dynamic-split`.
- Kept the two result files in `~/work/tries/dsp/measurements/2026-12-31-dynamic-split/`.
  The installed and local preset copies have SHA-256 prefix `32737a7debd7`.
  Left `z14-dynamic` active. No fresh mic or high-volume speaker test.

### Default and project handoff · 31 December 2026

The listener liked `z14-dynamic-split` and approved making it the default.
Changed only `preset-name` in the existing EasyEffects
`autoload/output/alsa_output.pci-0000_63_00.6.analog-stereo:Speakers.json`.
Verified the active preset, bypass off and both other output mappings unchanged.
To roll back the association, set that field to `z14-dynamic`.

**Repos:** `~/git/z14-audio` owns the tuning work, evidence, tests and plans.
`nixconfig` retains this history and any future host integration. Start the
new project by freezing the accepted preset and measurements, testing an
isolated gain path and comparing bounded loudness curves offline. Keep the
working output path unchanged during experiments. Any host rollout needs a
speaker-only route, tested volume handoff and rollback, and a separate plan here.

## Original proposal: one volume control before the effects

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
