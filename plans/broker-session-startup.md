# Keep Edge and Teams signed in across desktop sessions

**Repo:** nixconfig · **Status:** in progress

## Goal

Give Edge and Teams access to the existing Microsoft account on the first
launch after a Hyprland login. The work desktop module covers z14 and blac.

## Steps

- [x] Check the broker journal, Secret Service and `dsreg --status` on z14.
  The broker exited before serving requests when XWayland lost its `:0`
  socket. The saved primary refresh token was still present.
- [x] Keep the broker's X11 rendering workaround and allow GTK to fall back
  to Wayland. Finish PAM's keyring startup at graphical login with Home
  Manager's `services.gnome-keyring` and the `secrets` component.
- [x] Test the launcher on private session buses with and without an X display.
  Check the active session's broker and keyring without requesting tokens.
- [ ] Apply the changes locally where possible and record rollout limits.

## Rollout

Both desktops rebuild locally. Keep the current desktop session running.
Check login after a normal restart, including a delayed first app launch.
If the fallback causes rendering issues, revert the GTK backend change;
leave the saved accounts, keyring and device registration untouched.
