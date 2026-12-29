# Playah source selection

**Repos:** phonkd/playah, phonkd/soundport, nixconfig · **Status:** in progress

- [x] Use one urgency-aware decision for a recording. Compare eligible
  registered audio and Soundport offers alongside enabled stream adapters.
  Keep explicit choices and edition checks. A catalogue URL cannot play audio.
- [x] Include a verified Spotify handoff only for a desktop with a ready
  Soloist receiver. Keep credentials local and preserve queue and history.
  Prepare the next recording without starting any device.
- [ ] Exercise both deadlines, provider failures, receiver controls and
  listening reports using fixtures. Check live capability and metadata only.
- [ ] Publish the tested packages, update their pins, compare closures and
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

Rollback: restore the previous pins and desktop settings, deploy 206 while
idle and refresh the CLI. Keep PostgreSQL, pairing and private files in place.
