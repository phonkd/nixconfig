# Use Soundport from the permanent Playah server

**Repos:** phonkd/playah, nixconfig · **Status:** done

## Goal

Keep the normal `playah` command on 206-dev. Use the VM's existing users,
library, queue, listening history and autoplay settings. Soundport handles
private uploads and explicit provider link lookups. Audio output stays on the
listener's machine. Google catalogue access cannot clear YouTube playback
challenges.

## Steps

- [x] Publish the checked Playah commits to internal Forgejo. Update only
  the Playah input and use the same build on the VM and desktop.
- [x] Allow 206 to reach the gateway on TCP 443. Pin the single Soundport
  hostname to the gateway's mesh address on 206. Check the live Headscale
  policy for drift and test the allowed and denied paths before applying.
- [x] Create a separate revocable resolve-and-stream key for the owner.
  Store the private configuration under `/var/lib/playah` with mode 0600.
  Only its path belongs in the systemd environment.
- [x] Back up the VM database and test the restore. Check the player,
  sessions and connections, then deploy 206 from committed main while idle.
  Refresh the installed client, verify the authenticated connection, CLI
  lookups, backup timers, settings and data. Leave playback to the listener.

## Verification, 2026-12-29

`deploy 206 main` activated `5ceabd1`, which includes the configuration
change `a378228`. Only a planning document changed between the two revisions.
Playah restarted while idle. PostgreSQL and Soundport stayed up. Both backup
timers are enabled for 01:15. Playah `10dd8fe` (0.22.0-dev) on both machines
has binary SHA-256 `cf1489d1c0436f973ca8d0217e2e5cb6b8855214559e6a04aef915ab55e2b96d`.

Headscale checked live policy tests before applying. Omitting the grant made
the expected TCP 443 test fail. The rule covers the gateway's shared HTTPS
listener; ports 22, 53, 80 and 8080 remain denied from 206. The VM resolves
`soundport.home.phonkd.net` to `100.64.0.5` and verified its TLS certificate.

`/var/lib/playah/soundport.json` belongs to `playah`, mode 0600. The VM
generated the `Playah (206-dev)` key and registered its digest through the
Soundport database role for the matching owner. Device access returned 403.
Authenticated direct and queued lookups for a missing upload returned 404.
`playah autoplay preview local-v2` showed ten recommendations. Explicit
`playah resolve ID --soundport --provider spotify --explain` and
`--provider youtube-music` lookups returned official links. The private
library was empty. No live playback or listening reports were generated.

`/var/backup/postgresql/playah-pre-022-6IWBtnT5.dump` restored into a
disposable database, removed after verification. The restore and live
database before and after deployment matched: schema 16, 2,927 recordings,
1,402 saves, 8 albums, 43 playlists, 2,313 positions, 27 listening reports,
`local-v2` enabled. Data-only SHA-256 with `--no-owner --no-privileges
--restrict-key=PlayahSoundportVM20261229`:
`784122b24fd4bc902e5657cb4ae9f31ec92c77723733a3120c41e21995a49ee4`.

## Recovery

Preserve the private file separately from the database dump. To replace it,
issue a resolve-and-stream key under Soundport → Server access. Write
`{"server":"https://soundport.home.phonkd.net","users":{"phonkd":"sp_REPLACE_ME"}}`
privately with the ownership and mode above. Restart Playah when idle, check a
lookup and revoke the superseded key. The workstation key is independent.

Revert the Playah pin, service setting and hostname entry, deploy 206 and
refresh the desktop client. Revoke only the VM key and withdraw the new
outbound policy rule after checking for drift. Keep the gateway's existing
Soundport route. No schema change or data transfer between machines.
