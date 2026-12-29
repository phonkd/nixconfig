# z14 Bluetooth master snapshots

**Repos:** nixconfig and the internal aptx-linux mirror. **Status:** in-progress

Keep E's tested playback and microphone policy with upstream resume handling.
Pin BlueZ and PipeWire by commit and hash; keep blac on the existing stack.

- [x] Preserve the ABI 16 mirror and add the reviewed ABI 17 commit on
  `pipewire-abi17`. No encoder blob or unrelated fork changes.
- [x] Replace the three backports with master snapshots. Check the local
  LC3, reconnect and settings changes against upstream.
- [x] Build BlueZ, PipeWire, WirePlumber and aptX together. Verify codec
  loading independently of the active Teams call.
- [ ] Switch z14 with local sudo. Check aptX HQ and LL in pavucontrol,
  open E's mic and verify LC3 playback and capture, then check that HQ
  returns four seconds after the mic closes. Repeat after suspend.

## Pins and verification

The 2026-12-29 snapshots are BlueZ `fc302ab` (5.88) and PipeWire
`3181412` (1.7.0). Both contain the resume fixes. The local gaming
context, explicit duplex preset, capability probe and dual-bearer logic
still apply. The settings lifetime guard uses the new setter on 1.7.
The 1.6 variant still applies to blac. WirePlumber remains at 0.5.19.

Forgejo `phonkd/aptx-linux` branch `pipewire-abi17` at `324f929`
includes baizhu945's ABI layout update plus the endpoint companion flag,
the shifted LC3plus ID and plugin load assertions. The companion flag
lets HQ and LL share one endpoint. Future updates should check the
private interface version in `spa/plugins/bluez5/media-codecs.h` and
IDs in `spa/include/spa/param/bluetooth/audio.h`.

205-builder: BlueZ 41 passed, 2 skipped; PipeWire 83 passed; aptX encoder
and plugin 212 passed. All four outputs resolved offline on z14. The new
`spa-inspect` loaded the plugin and reported all six stock aptX codecs.

## First boot regression

After switching and rebooting, BlueZ had registered LC3 locally but E had
only Classic connected. A direct LE request timed out. Requesting LE while
scanning for LE advertisements produced both PAC transports. On z14, start
LE discovery during the two-second reconnect delay and release it when the
timer stops (connection, timeout, disconnect or device removal).

The first simulated call still failed: WirePlumber logged `no usable format`
for both test streams. PipeWire `aaddf99ab` removed node EnumFormat and
Format. Expose the follower formats read-only for 0.5.19 alongside the new
PortConfig interface. Recheck this workaround when WirePlumber migrates.

## Live retest on z14

The initial eight-second window missed LE on a repeat connection. Retry
once after six seconds, reset when all audio profiles drop, and allow HFP
to arrive first. The revised build passed 83 PipeWire and 212 aptX tests.
Three Classic-first reconnects produced both PAC transports, stopped
discovery and exposed `bap-duplex` after 11, 14 and 9 seconds. A simulated
communication stream switched from aptX to duplex with active 48 kHz
stereo playback and mono capture. Playback returned to `aptx_adaptive`
after capture stopped. Temporary service overrides were removed.

The revised packages are running in the user session only. Local sudo
activation, reboot, suspend and a real Teams or Discord call remain unverified.

On updates check PipeWire's private Bluetooth codec ABI and the local patches
before moving the pins. Roll back the system generation if either transport
regresses, then revert the snapshot change to restore the backports.
