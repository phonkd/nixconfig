# Connect both Bluetooth audio transports

**Repo:** nixconfig   **Status:** in-progress

E should offer aptX Adaptive and LC3 duplex after a normal reconnect. BlueZ
5.87's preferred bearer selects only the first transport. PipeWire's profile
list can lack BAP until LE is connected.

- [x] Extend the existing PipeWire patch for devices explicitly configured
  for both A2DP sink and BAP. Request the missing transport once, resetting
  only on a full disconnect so phone handoffs remain possible.
- [x] Build the patched package and test Classic-first and LE-first on z14.
- [x] Confirm both profile families and restore Classic preference.
- [x] Activate the initial dual-bearer generation on z14.

The shared patch also ships on blac at its next rebuild. Roll back by restoring
the previous patch and restarting WirePlumber with the previous plugin.

## Live test notes

The immediate request in 0c77787 left Classic-only playback after a regular
connect. Starting with LE instead, WirePlumber requested A2DP but BlueZ
reported a page timeout during LC3 playback. Turning the card off allowed
the same A2DP request to succeed. Use PipeWire's two-second reconnect timer
before requesting the other bearer and its six-second profile timeout as
the fallback for a peer accepting only one transport.

On 2026-12-28, WirePlumber loaded the revised PipeWire 1.6.11 plugin via
a runtime user drop-in. Starting fully disconnected, LE-first connected
BAP at 11:32:06 and A2DP at 11:32:10. A regular Classic-first Connect
established A2DP at 11:32:32 and BAP duplex at 11:32:38. Both tests
ended with aptX Adaptive selected and LC3 duplex available. Removed the
test drop-in after verification so it cannot shadow the NixOS switch.

The local rebuild hit a 404 for theacrat/aptx-linux. Recovered a30bbd8
from baizhu945/aptx-linux and archived that revision under phonkd/aptx-linux
on internal Forgejo. A fresh archive fetch matched the original source hash.
The plugin built locally with remote builders disabled; all 97 tests passed.

## Resume and microphone switching (2026-12-29)

The patched generation is active. Suspend reset the controller from hci0
to hci1; only A2DP endpoints registered on the new adapter. Restarting
WirePlumber restored LC3. With autoswitch enabled and E's loopback input
selected, a communication stream switched aptX Adaptive to 48 kHz LC3
duplex and closing the microphone restored aptX after four seconds.

- [x] Backport BlueZ 3a09983 and 1608f83 plus PipeWire 823fd6e to notify
  and register late LE Audio support. Remove as each package catches up.
- [x] Set the tested WirePlumber defaults on z14, leaving blac's policy alone.
- [x] Build BlueZ, PipeWire, WirePlumber and the matching aptX plugin.
  All four outputs built on 205-builder and were copied to z14.
- [ ] The master snapshots in `z14-bluetooth-master.md` supersede the
  backports. Activate with the local z14 switch and check endpoint registration
  after the next resume. Look for both BAPSink/lc3 and BAPSource/lc3 in
  `journalctl -b -u bluetooth` following controller initialization. Verify
  that E's default input is `bluez_input.E4:58:BC:BE:26:6A`, then open and
  close a microphone stream and check the active profile in `pactl list cards`.
