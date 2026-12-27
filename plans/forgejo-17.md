# Upgrade Forgejo to 17

**Repo:** nixconfig · **Status:** done

## Goal

Upgrade Forgejo on 201-mono from 15.0.13 LTS to 17.0.5 while keeping the
repository, releases, Actions history and 205 runner registration intact.

## Steps

- [x] Check the v16 and v17 upgrade notes, SQLite health and live workload.
- [x] Select `forgejo` from a separate `nixpkgs-forgejo` input. Neither shared
      lock has 17.0.5; moving the shared unstable input would also change
      Tailscale and Traefik. Keep the existing NixOS service and its migrations.
- [x] Let active installer jobs finish. Verify a fresh pre-upgrade backup.
- [x] Run `deploy 201`. Check HTTPS, SSH, repository and release counts,
      database integrity and the runner's heartbeat after migration.

## Result (2026-12-27)

Rehearsed on an isolated copy, then waited for runs 15 and 16 to succeed.
Flushed queues, stopped Forgejo and compared the cold archive against the
original state with `tar --compare`. The root-only backup on 201 is
`/var/lib/forgejo-pre17-20261227.MYZTzLSz/state.tar` (contents of
`/var/lib/forgejo` excluding `dump/`, outside scheduled retention).
The previous system generation was 310.

The API reports 17.0.5 and healthy cache and database checks. SSH reported
the same `underplay` HEAD. Git fsck, SQLite integrity and Forgejo doctor
passed. Verified 7 published releases, 14 attachments (1,974,032,325 bytes),
16 runs and a fresh heartbeat from `205-podman`.

## Rollback and maintenance

Keep the pre-upgrade state separate from the live SQLite database. A NixOS
rollback alone cannot undo schema migrations. On failure, stop Forgejo,
preserve the failed state, restore the pre-upgrade files and activate the old
generation before reopening access. The 17.x series is supported through
2027-01-28; review the next stable release then.
