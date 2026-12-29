# Soundport on 206-dev

**Repos:** [phonkd/soundport](https://git.home.phonkd.net/phonkd/soundport), nixconfig · **Status:** done

## Goal

Test Soundport at `https://soundport.home.phonkd.net` from the tailnet.
Keep the workstation instance and both Playah services independent.

## Steps

- [x] Pin the reviewed Soundport flake from a private repository on the internal
  forge. Use its NixOS module on 206 with its own role, database, data directory
  and daily PostgreSQL dump. Keep provider registrations and keys out of Nix.
- [x] Bind to `100.64.0.21:8790`. Allow the gateway to reach that port through
  Headscale. Check the live policy for drift and run all policy tests before
  applying. Retain the current rules for Playah, SSH and other devices.
- [x] Route the exact hostname through Traefik on 201 with the internal IP
  filter, HTTPS and no access logs for the OAuth callback. Keep Soundport's
  own session and bearer authentication.
- [x] Deploy 206 and 201. Verify the certificate, router health, anonymous
  permissions, backup, and Playah continuity. Supply a single-use invitation
  to the owner without putting it in the repository or logs.

## Deployment and access

On 2026-12-28 `deploy 206` and `deploy 201` activated `50dd2c9` with Soundport
`555e825`. Headscale verified the policy against the live nodes, including
denials for SSH and Playah from the gateway. The HTTPS route serves the exact
packaged assets. Chromium rendered both login and invitation forms. All 34
existing Traefik routers stayed configured. Access logs and tracing are disabled
on the new router. A direct connection from the workstation to 8790 was blocked.

The first invitation creates the owner. To issue another, run
`ssh phonkd@100.64.0.21 sudo -u soundport soundport-invite` privately. Links
expire in 24 hours. Use the HTTPS callbacks shown in Sources. The service
starts at boot; missing provider registrations are supplied in the website.
The owner registered and connected Spotify and YouTube Music. See
[Playah on 206-dev](playah-soundport.md) for the subsequent client rollout,
including its separate server key and outbound HTTPS access.

PostgreSQL restarted for two seconds during role setup with playback idle.
Playah kept its PID, returned authenticated data and retained its data-only
checksum. Kept a pre-deploy dump at
`/var/backup/postgresql/playah-pre-soundport-UxRyZLWY.dump`. The first
`postgresqlBackup-soundport` dump restored into a disposable database with
all seven tables and the original encrypted installation check. The timer
runs daily at 01:15.

## Recovery

Disconnect the Playah clients before retiring Soundport. Remove the
route on 201, withdraw its narrow policy grant and disable
Soundport on 206. Preserve `/var/lib/soundport` (especially `master.key`
and `library/`) together with the matching database. The PostgreSQL timer
only covers database contents. No Playah migration or provider pairing.
