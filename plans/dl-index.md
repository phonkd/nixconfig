# dl.phonkd.net — browsable index of the public bucket

**Repo(s):** `nixconfig`   **Status:** done

## Goal

A public page at `https://dl.phonkd.net` that lists everything in the Garage
`public` bucket and picks up new or removed objects every hour, so links can be
found without already knowing an object's key.

## Approach

Garage 2.x has no anonymous S3 access and its website endpoint
(`s3.phonkd.net`) has no directory listing, so the server needs a key even
though the bucket is public. The existing `s3-browser` key (**R** on `public`
only, still in sops from the torn-down `browse.s3.phonkd.net` effort) covers
this, so no new credential is needed. Viewers authenticate with nothing.

Native options only, no glue code or custom units, all on `206-dev`:

- `fileSystems."/srv/dl"`: rclone FUSE mount (`fsType = "rclone"`,
  `system.fsPackages`) of `public` over the S3 API, read-only, with
  `dir-cache-time=1h`, so the listing refreshes hourly. `x-systemd.automount`
  + `nofail` mean boot doesn't depend on 201, and the mount is retried on
  next access. The rclone config is a sops template.
- `services.caddy`: `file_server browse` on `:8090` renders the listing.
  Any request for an existing file gets a `302` to `https://s3.phonkd.net/<key>`,
  so downloads go straight to Garage's website endpoint and never pass through
  206 or the FUSE mount. The mount is only used for listing.

On 201 (reverse proxy): a `phonkds.modules.dl` route `dl.phonkd.net` →
`192.168.3.206:8090`, public (no ipfilter, no authelia), and `dl.phonkd.net`
local DNS answers on both sides of `modules/dns.nix`, mirroring `s3.phonkd.net`.

## Steps

- [x] Verify the Caddy browse + file redirect config locally.
- [x] Add `modules/homelab/apps/dl-index.nix` + register in `builder.nix`.
- [x] Add `dl.phonkd.net` to `modules/dns.nix` (Mac resolver + 201 dnsmasq).
- [x] Deploy `206-dev`, then `201-mono` (`deploy <host> main`, so the unrelated
      dirty `flake.lock` stayed out). Verified through traefik: valid LE cert,
      root and subfolder listings, file `302` → `s3.phonkd.net` → `200`, and the
      key isn't visible in `ps` (`args2env`).
- [x] Public DNS: `dl.phonkd.net` CNAME → `ddns.phonkd.net` in Cloudflare (added
      by the user; verified on 1.1.1.1 and 8.8.8.8, and through the public IP).
- [x] Follow-up: `X-Robots-Tag: noindex, nofollow`, and `hide` `sus-isos` and
      the hash-named zip from the listing (they stay reachable by exact URL).
- [ ] Optional: rebuild the Mac to pick up the `dl.phonkd.net` resolver entry
      (only saves a hairpin; not needed for reachability).

## Open decisions

- Public, not tailnet-only: the request was for `dl.phonkd.net`. The objects
  are already public by URL. Only the full enumerable listing is new.
- `s3-browser` key reused rather than minting `dl-index`. It has the same
  scope, and rotating it means `garage key delete` + one sops edit.

## Risks / rollout

201 only gains one router and two DNS answers. Rollback is reverting the
commit. On 206 the mount is `nofail` + automount, so a Garage outage only
empties the listing.
