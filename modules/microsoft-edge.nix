{ self, ... }:
{
  # Broker-only integration: services.intune also installs the management
  # portal/agent. Reuse Microsoft's packaged 3.x units without that dependency.
  flake.nixosModules.microsoft-identity-broker =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.microsoft-identity-broker;
    in
    {
      options.services.microsoft-identity-broker = {
        enable = lib.mkEnableOption "Microsoft Identity Broker (experimental on NixOS)";
        package = lib.mkPackageOption pkgs "microsoft-identity-broker" { };
      };

      config = lib.mkIf cfg.enable {
        assertions = [
          {
            assertion = pkgs.stdenv.hostPlatform.system == "x86_64-linux";
            message = "Microsoft Identity Broker requires x86_64 Linux.";
          }
          {
            assertion = lib.versions.major (lib.getVersion cfg.package) == "3";
            message = "This integration requires the native Microsoft Identity Broker 3.x architecture.";
          }
        ];

        environment.systemPackages = [ cfg.package ];
        services.dbus.enable = true;
        services.dbus.packages = [ cfg.package ];
        # System D-Bus activates microsoft-identity-device-broker.service as
        # root; session D-Bus directly executes the user broker. No user unit,
        # dedicated service account, boot-time sign-in or enrollment command.
        systemd.packages = [ cfg.package ];
        services.gnome.gnome-keyring.enable = true;
        # The native broker's WebKitGTK sign-in needs GIO's dynamically loaded
        # TLS backend. Linking WebKit alone doesn't expose it in a Hyprland
        # session: without this, HTTPS fails with G_TLS_ERROR_UNAVAILABLE (0)
        # and the broker displays error 4b25j before sign-in can proceed.
        services.gnome.glib-networking.enable = true;

        # Reproduce only the directory creation from the official 3.0.2 DEB's
        # postinst. Its actual key paths differ from the release-note text.
        # Key material is runtime state and must never enter the Nix store.
        systemd.tmpfiles.rules = [
          "d /etc/microsoft/identity-broker 0755 root root -"
          "d /etc/microsoft/identity-broker/private 0700 root root -"
          "d /etc/microsoft/identity-broker/certs 0700 root root -"
        ];
      };
    };

  flake.nixosModules.microsoft-edge =
    {
      config,
      lib,
      pkgs,
      noughtyLib,
      ...
    }:
    {
      imports = [ self.nixosModules.microsoft-identity-broker ];

      config = lib.mkIf (config.noughty.host.is.nixosDesktop && noughtyLib.hostHasTag "work") {
        nixpkgs.config.allowUnfreePredicate =
          pkg:
          builtins.elem (lib.getName pkg) [
            "microsoft-edge"
            "microsoft-identity-broker"
          ];

        # Needs broker >= 3.0.2 (nixos-26.11 ships it; 26.05 had 3.0.1).
        services.microsoft-identity-broker.enable = lib.mkDefault true;
        # Already provided by the shared desktop baseline; keep the login
        # dependency explicit for this work-desktop integration.
        services.gnome.gnome-keyring.enable = true;
        security.pam.services.greetd.enableGnomeKeyring = true;

        home-manager.users.${config.noughty.user.name} = {
          # PAM unlocks the login keyring, but its --login daemon times out
          # unless the session completes startup with --start. Hyprland starts
          # graphical-session-pre.target without running GNOME's autostart.
          services.gnome-keyring = lib.mkIf (noughtyLib.hostHasTag "hyprland") {
            enable = true;
            components = [ "secrets" ];
          };

          # The broker's WebKitGTK sign-in window fails to paint its form under
          # Hyprland: on NVIDIA (blac, 2026-11-03) it exited with Wayland error
          # 71 or stayed blank; on AMD (z14) it went blank after WebKitGTK
          # 2.54.2 (2026-11-10), with only the page footer drawn. Use the native
          # session D-Bus launch configuration to scope software rendering to
          # this broker. Edge, Teams and other desktop apps keep acceleration.
          # Prefer X11 for that workaround. If the XWayland socket disappears,
          # GTK must still be able to start on Wayland for silent SSO.
          xdg.dataFile."dbus-1/services/com.microsoft.identity.broker1.service".text = ''
            [D-BUS Service]
            Name=com.microsoft.identity.broker1
            Exec=/run/current-system/sw/bin/env GDK_BACKEND=x11,wayland WEBKIT_DISABLE_DMABUF_RENDERER=1 WEBKIT_DISABLE_COMPOSITING_MODE=1 LIBGL_ALWAYS_SOFTWARE=1 /run/current-system/sw/bin/microsoft-identity-broker
          '';

          programs.microsoft-edge = {
            enable = true;
            package = pkgs.microsoft-edge; # Stable, from the locked Nixpkgs.
            # Hyprland isn't auto-detected as a GNOME desktop. Use the existing
            # Secret Service consistently, including PWA launches, through HM's
            # native option. NIXOS_OZONE_WL comes from the desktop baseline.
            commandLineArgs = [ "--password-store=gnome-libsecret" ];
          };
        };

        # The NixOS chromium policy module doesn't target Edge. Recommendations
        # preserve user/organization policy precedence, and never override CA.
        environment.etc."opt/edge/policies/recommended/nixconfig.json".text = builtins.toJSON {
          ClearBrowsingDataOnExit = false;
          DefaultCookiesSetting = 1;
        };
      };
    };
}
