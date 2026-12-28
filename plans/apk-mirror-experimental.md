# Google Play availability for experimental Morphe versions

**Repositories:** `apkmirror`, `nixconfig` · **Status:** in progress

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
