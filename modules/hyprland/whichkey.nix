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

        wayland.windowManager.hyprland.settings = {
          exec-once = [ "${lib.getExe' quickshell "qs"} -p ${overlay} -d" ];
          bindn = [
            "SUPER, apostrophe, exec, ${driver} 64"
            "ALT, apostrophe, exec, ${driver} 8"
          ];
          bindrn = [
            "SUPER, apostrophe, exec, ${driver} 0"
            "ALT, apostrophe, exec, ${driver} 0"
          ];
        };
      };
    };
}
