# Playah song matching on 206-dev

**Repos:** phonkd/playah, nixconfig · **Status:** done

- [x] Reproduce the reported library pick using only catalogue metadata.
  Check the difference between a failed match and a sign-in challenge.
- [x] Fix generated YouTube Music searches and handle incomplete artist
  credits. Keep editions distinct and verify playback with local fixtures.
- [x] Publish the tested Playah revision, update only its flake input and
  build the matching desktop command. Keep the workstation API separate.
- [x] Check playback, sessions, connections and backups before deploying
  206 while idle. Verify the reported song and recommendations using
  `playah resolve` and compare database contents without playing music.

## Reproduction, 2026-12-29

The original search for “MTG PRISM (Slowed)” included `-Prey` and returned
two unrelated songs. Using `Prey` in the query returned the correct 1:51
edition with all four artists. “RISADA CHUCK 01” needed the shorter query.
“MONTAGEM SANTA FE 2 (Super Slowed)” matched on title and edit, but the
provider listed only the lead artist. Nine of ten suggestions from the
reported `local-v2` preview matched before the update.

Playah 0.22.1-dev checks the full credit first, requires additional evidence
for a lead-only match and verifies the playback metadata separately. The
second search shares the first deadline. A sign-in refusal never triggers a
second search or an attempt to play a different version.

## Verification

`deploy 206 main` activated nixconfig `61a6cbd` with Playah `0e3cd8f`.
Only Playah changed in the system package comparison. The installed desktop
command and running VM executable have the same SHA-256:
`8a62a98e14f57901fe14ccfc24122221723c5265ac01261f20d0c60b31866a48`.
The Go suite, race tests, vet, flake checks, OpenAPI validation and client
cross-builds passed. The picker tests used a simulated sign-in challenge.

The regular desktop CLI matched all ten recommendations and the screenshot's
1:51 “MTG PRISM (Slowed)” with four artists. It rejected the original, alternate
and super slowed edits. Six other previously missed recordings matched as well.
These were metadata checks only. Sign-in can still block playback.

Playah restarted while idle. PostgreSQL and Soundport stayed up, both backups
remain scheduled, and the database checksum matched the [verified pre-0.22
backup](playah-soundport.md) before and after the change. The separate
workstation development server remains on 0.22.0-dev.

Rollback: revert the Playah input, redeploy 206 while idle and refresh the
desktop client. No database, provider credentials or policy changes.
