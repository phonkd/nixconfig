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
      quickshell = inputs.caelestia.inputs.quickshell.packages.${pkgs.system}.default;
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

        wayland.windowManager.hyprland.settings = {
          exec-once = [ "${lib.getExe' quickshell "qs"} -p ${overlay} -d" ];
          bindn = [
            ", Super_L, exec, ${driver} 64"
            "SUPER, Shift_L, exec, ${driver} 65"
            "SUPER, Control_L, exec, ${driver} 68"
            "SUPER, Alt_L, exec, ${driver} 72"
            "SUPER SHIFT, Control_L, exec, ${driver} 69"
            "SUPER SHIFT, Alt_L, exec, ${driver} 73"
            "SUPER CTRL, Shift_L, exec, ${driver} 69"
            "SUPER ALT, Shift_L, exec, ${driver} 73"
            # Swiss ch/de: ? is Shift+apostrophe, immediately right of 0.
            "ALT SHIFT, apostrophe, exec, ${driver} 8"
            "SUPER SHIFT, apostrophe, exec, ${driver} 64"
          ];
          bindrn = [
            "SUPER SHIFT, Shift_L, exec, ${driver} 64"
            "SUPER CTRL, Control_L, exec, ${driver} 64"
            "SUPER ALT, Alt_L, exec, ${driver} 64"
            "SUPER, Super_L, exec, ${driver} 0"
            ", Super_L, exec, ${driver} 0"
            "ALT SHIFT, apostrophe, exec, ${driver} 0"
            "SUPER SHIFT, apostrophe, exec, ${driver} 0"
          ];
        };
      };
    };
}
