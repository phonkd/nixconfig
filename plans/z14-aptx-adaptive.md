# aptX Adaptive playback on z14

**Repo:** nixconfig (+ 201-mono Garage bucket)  **Status:** in-progress

## Goal
Play to E (Bose) with aptX Adaptive from z14 for playback-only listening, instead
of AAC. E caps AAC at 192 kb/s (sep6 caps `... 82 ee 00`), the same total as the
LC3 48_4_1 duplex preset; aptX Adaptive runs at roughly 279-427 kb/s. E
advertises aptX Adaptive over A2DP to z14: remote endpoint sep10, codec 0xff,
vendor 0x000000d7, codec id 0x00ad. LC3 duplex stays the mode for using the mic.

## Approach
1. **A2DP must come back after LE-only reconnects.** Done in d8f3e04: the z14
   PipeWire patch now requests missing `bluez5.auto-connect` profiles once per
   new connection. Before, E's LE microphone alone marked the device connected
   and A2DP was never requested.
2. **Vendor tables.** theacrat/aptx-linux (clean-room Rust encoder plus
   PipeWire codec plugin, MIT) extracts its numeric tables at build time from
   Qualcomm's `libaptXAdaptiveEnc.so`. Source: the OnePlus 15,
   `/vendor/dsp/adsp/libaptXAdaptiveEnc.so` via adb, or the `dsp` partition of
   its full OTA. Only the R1/R2 `libaptXAdaptiveEnc.so` works; `Enc3`/`Enc4`
   are rejected by the build.
3. **Private blob hosting.** The blob is never committed or made public. It
   goes in a Garage bucket with global alias `blobs.home.phonkd.net`, website
   access enabled, behind a traefik route on 201 with `ipfilter = true`
   (tailnet/LAN only). Builds use `pkgs.fetchurl` with a fixed hash, so
   205-builder fetches it itself; no `requireFile`/`nix-store --add-fixed` step
   on each machine.
4. **Package** the plugin (pinned rev) with nixpkgs-unstable's rustPlatform
   (rustc 1.99; upstream needs >= 1.99) and `APTX_ADAPTIVE_SO` pointing at the
   fetched blob. `pkg-config` must report the patched PipeWire's plugindir so
   the passthrough finds the real aptX plugin. Install the cdylib as
   `lib/spa-0.2/bluez5/libspa-codec-bluez5-aptx.so` (upstream's `aptx` slot).
5. **z14 wiring:** on the existing pipewire/wireplumber user-unit drop-ins set
   `SPA_PLUGIN_DIR=<plugin>/lib/spa-0.2:<pipewire>/lib/spa-0.2`,
   `APTX_ADAPTIVE_SLOT=aptx`, `APTX_ADAPTIVE_DEFAULT_MODE=hq`. Skip upstream's
   WirePlumber guard script: it only matters for headsets that also expose
   aptX HD, and E has no aptX HD endpoint (SBC sep5, AAC sep6, aptX Adaptive
   sep10).

## Steps
- [x] A2DP auto-connect retry in the z14 PipeWire patch (d8f3e04); rebuild z14.
- [x] Vendor library. The phone (CPH2747 17.0.0.102, SM8850, not rooted)
      won't let adb read `/vendor/dsp`: it is a separate partition (sde53)
      that shell can't even stat. Took `dsp.img` from spike0en/oneplus_archive
      `CPH2747_16.0.2.401(EX01)_EU` firmware.7z (unmodified OTA images;
      sha256 matches the release's hash file) and dumped
      `adsp/libaptXAdaptiveEnc.so` with debugfs. Its .text/.rodata/
      .data.rel.ro/.data addresses, sizes and SHA-256s match upstream's
      known-good identity exactly. File sha256 1ac88157...f0c9, at
      `blobs.home.phonkd.net/aptx-adaptive/libaptXAdaptiveEnc.so`. The same
      image also has Enc3/Enc4 and `spf-aptx-adaptive3-ble-enc` (aptX
      Adaptive over LE), which are not used here.
- [x] Garage bucket + 201 traefik route (e285895; 201 deployed from branch
      `deploy/201-blobs` = 937ed80 + this change, so 201 got nothing else).
      HTTP 200 from z14 and 205-builder; not served via the public IP; no
      listing. Uploads go through the S3 API pinned to 201's tailnet IP
      (`curl --aws-sigv4 ... --resolve api.s3.w.phonkd.net:443:100.64.0.5`),
      because z14 resolves `api.s3.w.phonkd.net` publicly and ipfilter 403s it.
- [x] Package `modules/hosts/_z14-aptx-adaptive.nix` (source and cargo
      hashes verified on 205-builder). Still to do: the blob hash and wiring.
- [x] Build with the blob (205-builder): tables accepted; 97 upstream tests
      pass (92 codec unit tests incl. reference packets, no-alloc, sample
      rates). The plugin exports `spa_handle_factory_enum`.
- [x] z14 wiring: `aptxAdaptiveEnv` on the pipewire/wireplumber drop-ins.
- [ ] Rebuild z14 (needs the user's sudo); restart pipewire+wireplumber;
      check the WirePlumber log for `aptx-adaptive: aptX passthrough`.
- [ ] A2DP retry test: drop A2DP and reconnect E over LE only; A2DP should
      come back on its own.
- [ ] Pick "A2DP Sink, codec aptX Adaptive" in pavucontrol; listening test;
      `aptx-adaptive: drift` / `level` journal lines.

## Shared module and blac (2026-12-16)
The stack moved out of `z14.nix` into `modules/bluetooth-audio/` (in
`alwaysImport`): `noughty.bluetoothAudio.leAudio.enable` (unstable BlueZ +
experimental ISO, patched PipeWire/WirePlumber, E's 48_4_1 gaming rule) and
`noughty.bluetoothAudio.aptxAdaptive.enable` (plugin + SPA_PLUGIN_DIR, built
against whatever `services.pipewire.package` the host runs). The PipeWire and
WirePlumber patches lost their `z14-` prefix. z14 keeps the MT7922 CIS SDU
kernel patch and the greeter guard. Both z14 and blac enable both switches.

blac: Realtek RTL8922AU (`0bda:8922`, BT 5.3, `btusb.enable_autosuspend=n`)
reports cis-central/cis-peripheral/iso-broadcaster. LC3 duplex is untested
on it; aptX Adaptive needs only A2DP. E was not paired with blac yet.

`main` moved to nixos-26.11 (a9350f2) while this landed, and z14/blac stay on
26.05 until the Hyprland Lua port (plans/nixos-26.11.md). So blac builds from
branch `desktops-26.05` = abd4187 (last 26.05 main, what z14 runs) + this
refactor, from GitHub, so its own checkout and uncommitted changes stay
untouched.

- [ ] Build blac's system on blac (offloaded to 205); user switches.
- [ ] Pair E with blac (E in pairing mode; `bluetoothctl` over ssh).
- [ ] aptX Adaptive on blac; then try LC3 duplex on the Realtek.
- [ ] z14 picks up the refactor with its next rebuild (no behaviour change;
      PipeWire rebuilds because the patch file names changed).

## Open decisions
- **Bucket name / scope:** `blobs.home.phonkd.net` as a general place for
  private build inputs (Citrix could move there later). Alternative: a
  single-purpose bucket.
- **Default mode:** HQ on connect (upstream default). LL (~265 kb/s, lower
  latency) can be switched at runtime with `pw-cli set-param <id> Props
  '{ quality = 1 }'`.
- **If the phone only ships Enc3/Enc4:** stop and decide. Options are an older
  Snapdragon OTA that has the R1/R2 library, or reverse-engineering the newer
  one (no longer clean-room; for personal use only).

## Risks / rollout
- Experimental upstream: hardware-tested only on a B&W Px7 S2e. Bose is
  untested with this encoder. AKS-Logic's separate implementation once played
  on a QC Ultra gen 1, so Bose does accept aptX Adaptive from Linux.
- The plugin loads inside WirePlumber's bluez monitor. A crash there takes all
  Bluetooth audio down. Back out by removing the three environment variables,
  or boot the previous generation.
- 201 deploy: only the traefik route changes. 201 currently runs 937ed80;
  deploy a branch holding just this change unless `main` is going out anyway.
- Legal: personal interoperability use. The vendor library and the extracted
  tables are never published, and the bucket is not reachable from the internet.
