# Use Soundport from the permanent Playah server

**Repos:** phonkd/playah, nixconfig · **Status:** in progress

## Goal

Keep the normal `playah` command on 206-dev. Use the VM's existing users,
library, queue, listening history and autoplay settings. Soundport handles
private uploads and explicit provider link lookups. Audio output stays on the
listener's machine. Google catalogue access cannot clear YouTube playback
challenges.

## Steps

- [ ] Publish the checked Playah commits to internal Forgejo. Update only
  the Playah input and use the same build on the VM and desktop.
- [ ] Allow 206 to reach the gateway on TCP 443. Pin the single Soundport
  hostname to the gateway's mesh address on 206. Check the live Headscale
  policy for drift and test the allowed and denied paths before applying.
- [ ] Create a separate revocable resolve-and-stream key for the owner.
  Store the private configuration under `/var/lib/playah` with mode 0600.
  Only its path belongs in the systemd environment.
- [ ] Back up the VM database and test the restore. Check the player,
  sessions and connections, then deploy 206 from committed main while idle.
  Refresh the installed client, verify the authenticated connection, CLI
  lookups, backup timers, settings and data. Leave playback to the listener.

## Recovery

Revert the Playah pin, service setting and hostname entry, deploy 206 and
refresh the desktop client. Revoke only the VM key and withdraw the new
outbound policy rule after checking for drift. Keep the gateway's existing
Soundport route. No schema change or data transfer between machines.
