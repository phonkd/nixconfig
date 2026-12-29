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
The running audio session and Bluetooth daemon were left untouched.

On updates check PipeWire's private Bluetooth codec ABI and the local patches
before moving the pins. Roll back the system generation if either transport
regresses, then revert the snapshot change to restore the backports.
