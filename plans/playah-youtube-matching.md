# Playah song matching on 206-dev

**Repos:** phonkd/playah, nixconfig · **Status:** in progress

- [x] Reproduce the reported library pick using only catalogue metadata.
  Check the difference between a failed match and a sign-in challenge.
- [x] Fix generated YouTube Music searches and handle incomplete artist
  credits. Keep editions distinct and verify playback with local fixtures.
- [ ] Publish the tested Playah revision, update only its flake input and
  build the matching desktop command. Keep the workstation API separate.
- [ ] Check playback, sessions, connections and backups before deploying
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

Rollback: revert the Playah input, redeploy 206 while idle and refresh the
desktop client. No database, provider credentials or policy changes.
