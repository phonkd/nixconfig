# Upgrade Forgejo to 17

**Repo:** nixconfig · **Status:** in-progress

## Goal

Upgrade Forgejo on 201-mono from 15.0.13 LTS to 17.0.5 while keeping the
repository, releases, Actions history and 205 runner registration intact.

## Steps

- [x] Check the v16 and v17 upgrade notes, SQLite health and live workload.
- [x] Select `forgejo` from a separate `nixpkgs-forgejo` input. Neither shared
      lock has 17.0.5; moving the shared unstable input would also change
      Tailscale and Traefik. Keep the existing NixOS service and its migrations.
- [ ] Let active installer jobs finish. Verify a fresh pre-upgrade backup.
- [ ] Run `deploy 201`. Check HTTPS, SSH, repository and release counts,
      database integrity and the runner's heartbeat after migration.

## Rollback and maintenance

Keep the pre-upgrade state separate from the live SQLite database. A NixOS
rollback alone cannot undo schema migrations. On failure, stop Forgejo,
preserve the failed state, restore the pre-upgrade files and activate the old
generation before reopening access. The 17.x series is supported through
2027-01-28; review the next stable release then.
