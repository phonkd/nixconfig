# Google Play availability for experimental Morphe versions

**Repositories:** `apkmirror`, `nixconfig` · **Status:** done

Since December 23, the daily sync on `206-dev` has failed because Google
Play offers YouTube 21.51.370 and Morphe lists experimental 21.50.524.
The archive has 21.50.522. The user wants Google Play to remain the only
download source.

1. Use each device profile's latest Play download for both rolling discovery
   and exact catalog matches. Keep existing validated objects and S3 recovery.
2. After successful discovery, report unavailable experimental targets in
   the manifest and journal as warnings. Keep missing stable targets, Play
   outages, validation failures and storage failures fatal.
3. Exercise these cases with fake S3 and Play responses. Refresh only the
   `apkmirror` input, inspect the system changes and deploy to `206-dev`.
4. Check the real sync, public manifest, daily timer and monitoring. Leave
   the credentials, Android helper, storage policy and alert rule unchanged.

## Verification — December 29, 2026

All nine tests passed against both the checkout and the Nix package built
from application commit `be18823`. The deployed service exited 0 after
checking both apps on Google Play. Its only warning was YouTube 21.50.524.
All 20 existing APKs remained reachable with the expected sizes. The mirror
covered all six stable targets and four of five experimental targets for
Morphe 2.8.0. Mimir showed the daily timer active and no firing alert for
this service.
