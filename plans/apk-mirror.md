# Morphe APK mirror

**Repo(s):** `apkmirror`, `nixconfig`   **Status:** in progress — rolling Play archive rollout

## Goal

Keep original APKs for every stable and experimental YouTube and YouTube Music
version declared by the current stable Morphe patch release in a new Garage S3
bucket. Serve universal, ARM64 and x86_64 files through a public manifest to a
dedicated Morphe download-helper APK. Remove objects when no current manifest
entry references them.

## Approach

The `apkmirror` repository owns a headless Python synchronizer and a minimal
Android download helper. The synchronizer reads `patches-list.json` from the
exact Morphe patch release, keeps every stable and experimental target for
`com.google.android.youtube` and `com.google.android.apps.youtube.music`,
downloads universal, ARM64 or x86_64 original APKs, validates
package/version/signature, uploads content-addressed objects, publishes the
manifest last, and cleans only unreferenced objects below those package
prefixes. Existing historical APKs are validated one-time imports. New missing
targets are acquired only from Google Play using ARM64 and x86_64 device profiles;
Google does not serve arbitrary old versions, and there is no APKMirror/APKPure
fallback. A rolling archive also captures each newly served Play release before
Morphe requires it. Rolling files survive catalog cleanup; above the default 100
GiB cap, the oldest rolling files not required by Morphe are evicted first. The
Android helper implements Morphe's existing download-helper contract; Morphe
Manager is not forked.

Garage serves anonymous reads through its existing website endpoint. S3 write
credentials remain only on `206-dev`; the Android app receives no credentials.

## Nix changes

- Add a homelab module for the synchronizer package, S3 environment, systemd
  service and daily timer on `206-dev`.
- Read a dev-only Garage key and dedicated Google Play credentials from
  `/home/phonkd/.config/apkmirror/s3.env` on `206-dev`; the user-only file is
  provisioned outside the Nix store. The dedicated account's email and long-lived
  AAS token are configured, and a real Google Play YouTube download passed full
  validation. See the **Continuation runbook — completed handoff** section in
  `/home/phonkd/work/tries/apkmirror/PLAN.md` for token replacement and verification
  steps.
- Create the bucket, website access and least-privilege key with Garage's native
  CLI because the Garage NixOS module has no declarative bucket/key options.
- Do not alter the existing `public`, Loki or Mimir buckets.

## Verification

- Run Python syntax and behavior checks against local fixtures/fake S3.
- Exercise exact-version provider resolution and APK validation without
  publishing unverified files.
- Build the Android helper and inspect its manifest for protocol v3 support.
- Evaluate the affected NixOS configuration and inspect the generated units.
- After deployment, create the Garage resources, run one sync, download the
  manifest and an APK through the public endpoint, and verify obsolete-object
  cleanup with a dry run before deletion.

## Rollout

Commit only when explicitly requested. Deploy only when explicitly requested.
Existing dirty files, including `flake.lock` and `result`, are not part of this
change.
