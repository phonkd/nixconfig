# Playah online search and listening history

**Repos:** phonkd/playah, nixconfig · **Status:** in-progress

Let listeners play or queue a search result without saving it. Keep a private
record of the portions heard, seeks and selection context for later ranking.

- [x] Build and test the CLI, API and additive schema migration with disposable
  databases. Check that previewing results creates no durable activity.
- [ ] Publish the reviewed revision on internal Forgejo and update just the
  Playah pin. Verify a VM backup and check for active listeners before `deploy 206`.
- [ ] Check the upgraded service and desktop client, compare existing data and
  verify a new backup. Leave the local development database separate.

The old binary cannot migrate a newer schema. Keep the pre-upgrade dump and
previous generation. If rollback is needed, preserve any newer writes first,
then restore to a separate database and verify before switching.

Playah `a5f02ac` (0.21) adds schema 16. Before activation, restored the
VM's `/var/backup/postgresql/playah-pre-016-eQ63EO0Q.dump` in an isolated
PostgreSQL 18 cluster, checked the contents against the primary and applied
the migration twice. All 16,003 rows and two sequences were preserved. The
archive is a private custom-format dump (SHA-256
`dbee5e4aaa6099cb4bcd842b05b9ee8e6fcaf9bdefdd3b6007fac830dffd3017`).
Restore it with `pg_restore --no-owner --no-privileges --single-transaction`
as `playah` into a new database. Keep it separate from nightly SQL dumps.
