# Z14 built-in speaker default · 31 December 2026

**Status: done.** EasyEffects user configuration only.

The listener preferred `z14-dynamic-punch` on music and approved switching
now and making it the built-in speaker default. This supersedes the
`z14-dynamic-split` choice in [the earlier handoff](laptop-speaker-loudness.md).
DSP tests and original presets remain in `~/git/z14-audio`.

1. Verify the installed Punch preset against the tested copy. Confirm the
   default analog sink, active `analog-output-speaker` port, disconnected
   headphone jack, normal listening gain and bypass off.
2. Load Punch and change only `preset-name` in the existing EasyEffects
   `autoload/output/alsa_output.pci-0000_63_00.6.analog-stereo:Speakers.json`.
   Preserve volume, all other mappings and the route. No system deployment.
3. Check the loaded preset, port, bypass, levels and persisted associations.
   Rollback: on the speaker port, select `z14-dynamic-split` and restore
   that name to the Speakers entry. No live volume automation.

The first guard stopped the switch from the quiet preset during full-volume
playback. After the listener paused and reduced the level, the speaker port
was active, the jack disconnected and the sink suspended at 37.5%. Loaded
the verified `z14-dynamic-punch` and saved the Speakers entry. Verified Punch
active, bypass off, volume unchanged and the original USB and Bluetooth
associations byte-for-byte intact. No service restart or forced reconnection.
