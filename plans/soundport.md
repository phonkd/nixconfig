# Soundport on 206-dev

**Repos:** phonkd/soundport, nixconfig · **Status:** in-progress

## Goal

Test Soundport at `https://soundport.home.phonkd.net` from the tailnet.
Keep the workstation instance and both Playah services independent.

## Steps

- [ ] Pin the reviewed Soundport flake from a private repository on the internal
  forge. Use its NixOS module on 206 with its own role, database, data directory
  and daily PostgreSQL dump. Keep provider registrations and keys out of Nix.
- [ ] Bind to `100.64.0.21:8790`. Allow the gateway to reach that port through
  Headscale. Check the live policy for drift and run all policy tests before
  applying. Retain the current rules for Playah, SSH and other devices.
- [ ] Route the exact hostname through Traefik on 201 with the internal IP
  filter, HTTPS and no access logs for the OAuth callback. Keep Soundport's
  own session and bearer authentication.
- [ ] Deploy 206 and 201. Verify the certificate, router health, anonymous
  permissions, backup, and Playah continuity. Supply a single-use invitation
  to the owner without putting it in the repository or logs.

## Recovery

Remove the route on 201, withdraw its narrow policy grant and disable
Soundport on 206. Preserve `/var/lib/soundport` (especially `master.key`
and `library/`) together with the matching database. The PostgreSQL timer
only covers database contents. No Playah migration or provider pairing.
