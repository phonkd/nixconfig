# Playah source selection

**Repos:** phonkd/playah, phonkd/soundport, nixconfig · **Status:** done

- [x] Use one urgency-aware decision for a recording. Compare eligible
  registered audio and Soundport offers alongside enabled stream adapters.
  Keep explicit choices and edition checks. A catalogue URL cannot play audio.
- [x] Include a verified Spotify handoff only for a desktop with a ready
  Soloist receiver. Keep credentials local and preserve queue and history.
  Prepare the next recording without starting any device.
- [x] Exercise both deadlines, provider failures, receiver controls and
  listening reports using fixtures. Check live capability and metadata only.
- [x] Publish the tested packages, update their pins, compare closures and
  deploy 206 while idle after checking backups. Refresh the desktop CLI
  and recheck configuration, database contents and services.

## Selection and preparation

Playah ranks sources for the same recording. A click balances verified quality
and startup delay. The next queue occurrence or autoplay prediction gets up to
ten seconds for quality-first selection. Playah reads up to 256 KiB from a
selected file or cacheable registration. Soundport warms private uploads.
The Spotify receiver owns its cache and receives no lookahead commands.

The desktop package references the existing Soloist state and binary outside
the Nix store. The idle workstation service recovered its login on restart
without changing pairing or database contents. Its PostgreSQL process stayed
up. Only an idle, signed-in receiver enables a Spotify offer; the CLI checks
ownership again before dispatch. The VM needs no audio device or control key.

## Verification, 2026-12-29

`deploy 206 main` confirmed `2b9ee65`. Only Playah (`3bebc54`, 0.23.0-dev)
and Soundport (`8d58e00`, 0.1.1-dev) changed in the package comparison. Both
services restarted while idle. PostgreSQL stayed up. Backup timers remain
active. The global desktop command and VM run identical Playah executables
(`dcb15e2bc4941ee3a44d79fed9d27a3be8dd5efc5b2af90c7d2a3043993972fe`).

The Go suites, race tests, vet and Nix checks passed on Linux. Playah also
passed OpenAPI validation, Windows and macOS cross-builds and the isolated
restore test. Fixtures covered a simulated YouTube sign-in challenge in the
picker, concurrent source selection, cache permissions, a queue switching
between mpv and Soloist, device takeover, controls and observed reports.

The installed CLI advertised `desktop-soloist` for an interactive request to
a rejecting test server and omitted the header for a URL request. On 206,
Spotify-only opens for both reported recordings returned 201 with the exact
handoff and no URL for a capable client; the same requests without a receiver
returned 404. “MONTAGEM SANTA FÈ” took 202 ms and “MTG PRISM (Slowed)” 65 ms
to authorize. Neither measurement includes audio startup. No device commands
were issued. Live audio and natural track transitions await listener playback.

The queue was empty, `local-v2` remained on, preview returned ten suggestions,
and the VM still had 2,927 recordings, 1,402 saves, 8 albums, 43 playlists,
2,313 positions and 27 reports. Both Soundport keys still lack control
permission. Data-only hashes matched before and after activation and checks
(`pg_dump --data-only --no-owner --no-privileges --restrict-key=PlayahSoundportVM20261229`):

- Playah: `784122b24fd4bc902e5657cb4ae9f31ec92c77723733a3120c41e21995a49ee4`,
  matching the [verified archive](playah-soundport.md).
- Soundport: `2d93d0e5c7c5c54715f2998bdcaa351f31951401052a02ba5676da52dff1b237`,
  also verified by restoring `/var/backup/postgresql/soundport-pre-011-kjmYMjFb.dump`
  into a disposable database. Preserve the master key separately.

Rollback: revert `2b9ee65`'s Playah and Soundport pins and desktop settings,
deploy 206 while idle and refresh the CLI. No schema changes. Keep PostgreSQL,
the user service, pairing and private files in place.
