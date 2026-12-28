# ICA launcher on z14 and blac

Pin the tailnet Forgejo flake and enable its NixOS module on z14 and blac.
Use the pinned launcher package so both systems build the same runtime as CI.
Fetch the vendor archive from Forgejo LFS with a fixed SHA-256. Access depends
on the tailnet boundary; keep Forgejo off the public internet.

Verify the archive and flake without credentials, evaluate both hosts, deploy
from local main and verify the installed command on each reachable host.

Configuration complete: both hosts evaluated with the same package and MIME
association. Both use local rebuilds. Activation is pending: z14 requires
interactive sudo and blac is offline. The same package is available on z14
through `~/.local/bin/rea-icaclient` until the first system switch.
