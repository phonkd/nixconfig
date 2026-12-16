{ inputs, ... }:
{
  flake.homeModules.hyprland-whichkey =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      source = pkgs.fetchFromGitHub {
        owner = "MerelyPerfect";
        repo = "hypr-whichkey";
        rev = "7671c88fb378359b2aaae62dc6afb1be512a01c8";
        hash = "sha256-ooXLWFrJ1qy/QLPcmAgpnjhqK5o0xc3o3UEzNiYsHLE=";
      };
      quickshell = inputs.caelestia.inputs.quickshell.packages.${pkgs.stdenv.hostPlatform.system}.default;
      driver = "${source}/drivers/hypr-whichkey";
      overlay = pkgs.runCommand "hypr-whichkey-shell.qml" { } ''
        cp ${source}/quickshell/shell.qml "$out"
        chmod u+w "$out"
        # Include Alt-only (8) alongside Super-only (64) bindings.
        substituteInPlace "$out" --replace-fail \
          '(b.modmask & 64)' '(b.modmask & 72)'
      '';
    in
    {
      config = lib.mkIf config.wayland.windowManager.hyprland.enable {
        xdg.configFile."hypr-whichkey/config.json".text = builtins.toJSON {
          font = "JetBrainsMono Nerd Font";
          hide = [
            "^mouse"
            "hypr-whichkey"
          ];
        };

        # The shell driver rather than upstream's drivers/whichkey.lua: that
        # one polls for a held SUPER, while these show the overlay only on
        # SUPER/ALT + apostrophe, and for Alt binds too. Non-consuming, so
        # the key still reaches the window.
        wayland.windowManager.hyprland.settings =
          let
            toLua = lib.generators.toLua { };
            driverBind = mods: mask: opts: {
              _args = [
                "${mods} + apostrophe"
                (lib.generators.mkLuaInline "hl.dsp.exec_cmd(${toLua "${driver} ${mask}"})")
                # Hidden from the overlay itself by the `hide` regex above.
                ({ description = "run hypr-whichkey"; non_consuming = true; } // opts)
              ];
            };
          in
          {
            on = [
              {
                _args = [
                  "hyprland.start"
                  (lib.generators.mkLuaInline "function() hl.exec_cmd(${toLua "${lib.getExe' quickshell "qs"} -p ${overlay} -d"}) end")
                ];
              }
            ];
            bind = [
              (driverBind "SUPER" "64" { })
              (driverBind "ALT" "8" { })
              (driverBind "SUPER" "0" { release = true; })
              (driverBind "ALT" "0" { release = true; })
            ];
          };
      };
    };
}
