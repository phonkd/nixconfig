# Playah on 206-dev

**Repos:** phonkd/playah (Forgejo), nixconfig · **Status:** in-progress

## Goal

Keep the library and playback server running through desktop logouts and local
development builds. The CLI still plays through mpv on the listener's machine.

## Steps

- [ ] Publish the reviewed Go source, flake package and upstream NixOS module on
  internal Forgejo. Keep runtime data, tokens and pairing out of Git and Nix.
- [ ] Pin the flake over HTTPS like the other internal inputs. Enable its module
  on 206 only. Use PostgreSQL 18 with local peer authentication, daily database
  backups and a listener on 100.64.0.21:8080 through tailscale0 only.
- [ ] Deploy with `deploy 206`. Restore a newly verified local snapshot to an
  empty database and compare contents before directing the CLI to the VM.
- [ ] Check authentication, the library, history, provider tools, startup and
  backup recovery. Leave the paired Spotify speaker on the audio workstation.

## Rollout and recovery

The tailnet supplies transport encryption. There is no new public route. Keep
the original local cluster and services for development. The databases diverge
after cutover: preserve a fresh dump of the VM before reverting the host or
moving listening back to the workstation. Never overwrite either live database.
