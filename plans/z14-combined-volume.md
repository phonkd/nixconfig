# One speaker volume control before compression · 31 December 2026

**Design only.** Live output remains [Punch in EasyEffects](z14-speaker-punch.md).
Keep the normal device picker, desktop slider, OSD, mute and volume keys.
App volumes set relative levels. The speaker compressor should receive the
mixed waveforms with system gain already applied. Do not rewrite app volumes.

## Candidate

Use the Z14's existing PipeWire output adapter for speaker processing.
`~/git/z14-audio/plans/inline-volume.md` covers a file-backed private sink
on the installed PipeWire 1.7.0 build. Its `audioconvert.filter-graph.0`
can map `capture.volumes` to two input gains in front of the LSP EQ,
compressor and limiter. Volume changes stay inside the node; neither a
new selectable device nor a process polling app levels is required for
that test. This omits the EasyEffects crystalizer. Any eventual switch
must avoid applying Punch twice and preserve EasyEffects on other outputs.

## Hardware questions before implementation

- The ALC294 analog output advertises hardware volume and mute. ACP merges
  `Master`, `Speaker` and the shared `PCM` element on the speaker path.
  `Master` and `PCM` are shared with the wired jack. A native graph mapping
  does not by itself take ownership of the physical mixer. Verify that the
  requested gain is applied exactly once, including residual `softVolumes`.
- First investigate a speaker-specific ACP path, with a conservative
  calibrated hardware level agreed for the trial. `modules/hosts/z14.nix`
  already supplies the ACP paths to both services for a mic adjustment.
  Keep the mic and shared include unchanged. Verify the actual behavior of
  the route volume API with a private model before proposing a host edit.
  Avoid a card-wide `api.alsa.soft-mixer` toggle or a forced maximum level.
- The filter is node-scoped, while the headphone jack is another port of
  that node. Require safe ordering **before** opening either port. A
  post-switch notification alone could allow a burst of speaker EQ into
  headphones. Prove muted startup, transition, graph removal, volume
  restore, queue flush and safe fallback on missing state or daemon restart.
  If the installed policy cannot enforce ordering, stop and reassess.

## Trial gates and rollback

No live trial until the listener agrees. First resolve abrupt mute and
sluggish volume response. Test jack insertion/removal, suspend/resume,
restarts, keys above 100%, balance, missing DSP, bypass, UI synchronization
and one pass through the limiter. Keep Bluetooth, USB and remote outputs
independent. Preserve the current user presets and associations. Any future
rollout needs an explicit muted rollback to stock mixer paths, normal
per-port volumes and the existing EasyEffects speaker association.
