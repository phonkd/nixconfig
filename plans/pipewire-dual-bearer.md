# Connect both Bluetooth audio transports

**Repo:** nixconfig   **Status:** in-progress

E should offer aptX Adaptive and LC3 duplex after a normal reconnect. BlueZ
5.87's preferred bearer selects only the first transport. PipeWire's profile
list can lack BAP until LE is connected.

- [ ] Extend the existing PipeWire patch for devices explicitly configured
  for both A2DP sink and BAP. Request the missing transport once, resetting
  only on a full disconnect so phone handoffs remain possible.
- [ ] Build the patched package and test Classic-first and LE-first on z14.
- [ ] Confirm both profile families and restore Classic preference.

The shared patch also ships on blac at its next rebuild. Roll back by restoring
the previous patch and restarting WirePlumber with the previous plugin.
