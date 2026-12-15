# Rusty Teams on blac and z14

**Repo(s):** nixconfig · **Status:** done

Pin the upstream stable Flatpak bundle in the existing work module, which
applies to `blac` and `z14`. Keep Teams for Linux available for work sign-in.

The Nix syntax and bundle checksum passed verification. Rusty Teams 0.9.0 is
installed for the current user on `z14`, and its demo started. System
activation requires interactive sudo. `blac` is offline and will pick up the
package on its next rebuild.

## Follow-up on blac

- [ ] After rebuilding `blac`, open Rusty Teams and set **Settings → General →
  Teams session browser** to **Microsoft Edge**. This lets Rusty Teams use the
  same Microsoft identity broker as Teams for Linux. Restart Rusty Teams and
  enter the same work email if prompted. The browser preference is local to
  each user's Flatpak installation.
