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
- [ ] Activate the NixOS generation on z14 (local sudo required).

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
