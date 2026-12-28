# Playah online search and listening history

**Repos:** phonkd/playah, nixconfig · **Status:** done

Let listeners play or queue a search result without saving it. Keep a private
record of the portions heard, seeks and selection context for later ranking.

- [x] Build and test the CLI, API and additive schema migration with disposable
  databases. Check that previewing results creates no durable activity.
- [x] Publish the reviewed revision on internal Forgejo and update just the
  Playah pin. Verify a VM backup and check for active listeners before `deploy 206`.
- [x] Check the upgraded service and desktop client, compare existing data and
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

`deploy 206` confirmed `36c8aee` on 2026-12-28. The API restarted while idle;
PostgreSQL stayed up. The upgraded database matched the rehearsal, and a
fresh nightly dump restored with identical data and sequences. The refreshed
desktop `playah search --online` returned ten results in 611 ms. An isolated
VM database and silent desktop player verified that a one-second rewind
counted as 1,000 ms replayed. Production still contained only the original
15 reports, with unknown ranges preserved. Autoplay remained off.

## Follow-up: expired picks

- [x] Reproduce a missing search result while the picker is open. Refresh
  interactive choices once, requiring the exact provider IDs. Keep the
  original ranks, queue order and revision. Test with disposable data.
- [x] Update the Playah pin, verify a fresh VM backup and deploy while idle.
  Check the installed CLI and VM using silent audio on an isolated account.

Playah `5a6b60b` (0.21.1) keeps schema 16. After evicting the displayed
results, the original client returned 404. With this patch, the picker
recovered the chosen provider ID even when two identically labelled songs
swapped places. A missing version cancelled the whole edit. YouTube sign-in
requests have their own error and an official link for explicit selections.
The pre-deployment backup restored with all 16,007 rows and both sequences.

`deploy 206` confirmed `c28bf64` on 2026-12-28. The desktop CLI and VM
use the same binary. PostgreSQL stayed up and the production data-only
dump was identical before and after the upgrade. Autoplay remained off.

On a disposable VM database, the desktop picker showed ten live results.
Restarting the test API while the picker was open invalidated the IDs.
The client recovered the exact song, played registered silence through
mpv's null output and recorded its original rank (3). There were no saves
or queue entries. A simulated sign-in request returned the official link
without leaking diagnostics or creating a listen. The test database was
removed. A separate metadata check on the VM encountered a real YouTube
sign-in request; audio availability for that recording remains unverified.
