# Playah on 206-dev

**Repos:** [phonkd/playah](https://git.home.phonkd.net/phonkd/playah), nixconfig · **Status:** done

## Goal

Keep the library and playback server running through desktop logouts and local
development builds. The CLI still plays through mpv on the listener's machine.

## Steps

- [x] Publish the reviewed Go source, flake package and upstream NixOS module on
  internal Forgejo. Keep runtime data, tokens and pairing out of Git and Nix.
- [x] Pin the flake over HTTPS like the other internal inputs. Enable its module
  on 206 only. Use PostgreSQL 18 with local peer authentication, daily database
  backups and a listener on 100.64.0.21:8080 through tailscale0 only.
- [x] Deploy with `deploy 206`. Restore a newly verified local snapshot to an
  empty database and compare contents before directing the CLI to the VM.
- [x] Check authentication, the library, history, provider tools, startup and
  backup recovery. Leave the paired Spotify speaker on the audio workstation.

## Rollout and recovery

The tailnet supplies transport encryption. There is no new public route. Keep
the original local cluster and services for development. The databases diverge
after cutover: preserve a fresh dump of the VM before reverting the host or
moving listening back to the workstation. Never overwrite either live database.

## Operating the deployment

As of 2026-12-29 the desktop `playah` and 206-dev run Playah 0.23.0-dev
with Soundport 0.1.1-dev. See [source selection and desktop playback](playah-source-selection.md)
for the active revisions and [VM connection and recovery](playah-soundport.md)
for the private configuration and backup.

`deploy 206` activated `6244dd4` with Playah `fda10e8` on 2026-12-28.
`playah.service`, `postgresql.target` and `postgresqlBackup-playah.timer`
are enabled at boot. Playah recovered after a controlled exit on the empty
instance. Only the tailnet IP listens on 8080. PostgreSQL uses its Unix socket.
The first VM backup restored into a disposable database with identical data and
sequences. The timer writes `/var/backup/postgresql/playah.sql.gz` daily at
01:15 and retains the previous dump on the same VM. Restore as `playah` with
`psql -X -v ON_ERROR_STOP=1 --single-transaction` into a fresh database owned
by `playah`. Verify it before switching.

On the desktop `playah` invokes the `.#playah` client with mpv, fzf and
the local Soloist launcher. The paired receiver runs in the workstation
user service and owns Spotify playback. The client's
token is private to the user at `~/.config/playah/token`. The development
checkout's `./playah` still targets localhost. For an upgrade, update just the
`playah` input, review and commit, then deploy 206 when playback is idle.
Refresh the installed client from this checkout with
`nix build .#playah --out-link ~/.local/share/playah`; `~/.local/bin/playah`
points into that GC root.
