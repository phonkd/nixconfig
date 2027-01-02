# One compositor module; shared shell, wallpaper and session services are in gui-session/.
{ self, inputs, ... }:
let
  homeModule = { config, lib, pkgs, osConfig ? null, ... }:
    let
      scope = import ./gui-session/_scope.nix { inherit config lib pkgs self inputs osConfig; };
      monique = inputs.monique.packages.${pkgs.stdenv.hostPlatform.system}.default;
      inherit (scope) bind closeDsp cursorName cursorSize dispatch exec execDsp focusDsp
        generated groupbarMode groupBinds hy3 hy3Dsp hy3Package hyprctl
        kitty layout layoutSettings lua mod monitorsLua moveWindowDispatch moveWindowDsp
        scale toLua workspaceBinds zen;
      # Lid close follows Caelestia's "keep awake" toggle. That toggle is only a
      # Wayland idle inhibitor -- hypridle honours it, logind's lid switch does
      # not -- so Hyprland holds logind's handle-lid-switch lock (started with
      # the session below) and decides here instead: keep awake on -> only
      # blank the panel, so music, wifi and downloads carry on; off -> suspend
      # as before. Docked (an external monitor up) does nothing, like logind's
      # HandleLidSwitchDocked=ignore. A shell that doesn't answer isn't "true",
      # so it falls back to suspend.
      #
      # Works from the lid's *state*, not the switch edge, so it can run again
      # whenever a monitor goes away: closing the lid at the desk and then
      # pulling the dock used to leave the laptop awake in the bag until the
      # battery was flat, because the only check ran at close time (docked)
      # and logind's own re-check is the thing the inhibitor below blocks.
      jq = "${pkgs.jq}/bin/jq";
      # `closed` = called from the switch event itself, which is the truth even
      # if the ACPI state file still lags it.
      lidCheck = pkgs.writeShellScript "hypr-lid-check" ''
        if [ "''${1:-}" != closed ]; then
          ${pkgs.gnugrep}/bin/grep -qs closed /proc/acpi/button/lid/*/state || exit 0
        fi
        monitors=$(${hyprctl} monitors -j) || exit 0
        external=$(echo "$monitors" | ${jq} '[.[] | select(.name | test("^(eDP|LVDS|DSI)-") | not)] | length')
        [ "$external" -gt 0 ] && exit 0
        if [ "$(${lib.getExe' config.programs.caelestia.package "caelestia-shell"} ipc call idleInhibitor isEnabled)" = true ]; then
          for m in $(echo "$monitors" | ${jq} -r '.[].name | select(startswith("eDP"))'); do
            ${hyprctl} dispatch "hl.dsp.dpms({ action = 'off', monitor = '$m' })"
          done
        else
          ${pkgs.systemd}/bin/systemctl suspend
        fi
      '';
      # Re-check the lid whenever a monitor is removed. The pause lets the
      # rest of a dock's outputs go too, and rides out a dock that drops and
      # reconnects within a few seconds (the Thunderbolt G4 does). socat ends
      # with Hyprland's socket, which releases the inhibitor and hands the lid
      # back to logind for the greeter or a tty.
      lidWatch = pkgs.writeShellScript "hypr-lid-watch" ''
        ${pkgs.socat}/bin/socat -u \
          "UNIX-CONNECT:$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock" - |
          while IFS= read -r event; do
            case "$event" in
              monitorremoved\>\>*)
                ${pkgs.coreutils}/bin/sleep 5
                ${lidCheck}
                ;;
            esac
          done
      '';
      lidInhibit = "${pkgs.systemd}/bin/systemd-inhibit --what=handle-lid-switch --who=Hyprland"
        + " --why='Lid follows the Caelestia keep-awake toggle' --mode=block ${lidWatch}";

      # `hyprctl dispatch` takes a Lua dispatcher expression on 0.57 (it runs
      # `hl.dispatch(<argument>)`), not hyprlang's "dpms off" -- here and in
      # lidCheck above.
      dpmsAll = action: "${hyprctl} dispatch \"hl.dsp.dpms({ action = '${action}' })\"";

      # SHORTCUTS: add or change an entry in the lists below.
      # Each entry is (bind "MODIFIERS + KEY" <Lua dispatcher> "label" { flags }).
      # For example, to launch a program:
      #   (exec "SUPER + SHIFT + T" kitty { })
      # SUPER is the Windows key; `mod` is Alt. `exec` runs a shell command;
      # other dispatchers are Lua, e.g. "hl.dsp.window.float()" (Hyprland's
      # share/hypr/stubs/hl.meta.lua lists them). The label is what
      # hypr-whichkey shows. Flags: `repeatLocked` = repeat while held and work
      # while locked; `locked` = work while locked; `mouse` = mouse drag.
      # Group and workspace shortcuts are appended below; their layout-aware
      # definitions live in gui-session/_scope.nix.
      repeatLocked = { repeating = true; locked = true; };
      locked = { locked = true; };
      mouse = { mouse = true; };
      keybinds = [
        # Focus and move windows with Alt+H/J/K/L (left/down/up/right).
        (bind "${mod} + H" (focusDsp "l") "${dispatch "movefocus"} l" { })
        (bind "${mod} + J" (focusDsp "d") "${dispatch "movefocus"} d" { })
        (bind "${mod} + K" (focusDsp "u") "${dispatch "movefocus"} u" { })
        (bind "${mod} + L" (focusDsp "r") "${dispatch "movefocus"} r" { })
        (bind "${mod} + SHIFT + H" (moveWindowDsp "l") "${moveWindowDispatch} l" { })
        (bind "${mod} + SHIFT + J" (moveWindowDsp "d") "${moveWindowDispatch} d" { })
        (bind "${mod} + SHIFT + K" (moveWindowDsp "u") "${moveWindowDispatch} u" { })
        (bind "${mod} + SHIFT + L" (moveWindowDsp "r") "${moveWindowDispatch} r" { })
      ] ++ lib.optionals hy3 [
        # A | B | C (C focused) -> A | B/C. Binds on one key run in order:
        # split the left neighbor vertically, return, then join its split.
        (bind "${mod} + minus" (hy3Dsp "move_focus" [ "l" ]) "hy3:movefocus l" { })
        (bind "${mod} + minus" (hy3Dsp "make_group" [ "v" ]) "hy3:makegroup v" { })
        (bind "${mod} + minus" (hy3Dsp "move_focus" [ "r" ]) "hy3:movefocus r" { })
        (bind "${mod} + minus" (hy3Dsp "move_window" [ "l" ]) "hy3:movewindow l" { })
      ] ++ groupBinds ++ [
        # Window actions and apps.
        (bind "${mod} + F" "hl.dsp.window.fullscreen()" "fullscreen 0" { })
        (bind "SUPER + Q" closeDsp (dispatch "killactive") { })
        (bind "SUPER + SPACE" "hl.dsp.window.float()" "togglefloating" { })
        (exec "${mod} + B" zen { })
        (exec "${mod} + V" kitty { })
        (exec "${mod} + Y" "${pkgs.rofi-rbw-wayland}/bin/rofi-rbw" { })
        (exec "${mod} + X" "${pkgs.yubioath-flutter}/bin/yubioath-flutter" { })
        (exec "SUPER + D" "${pkgs.rofi}/bin/rofi -show combi" { })
        (exec "SUPER + E" "${pkgs.nautilus}/bin/nautilus" { })
        (exec "SUPER + L" "${pkgs.hyprlock}/bin/hyprlock" { })
        (bind "SUPER + SHIFT + E" "hl.dsp.exit()" "exit" { })

        # Screenshots. code:10/11/12 are the physical 1/2/3 keys, so
        # Alt+Shift still works with the Swiss keyboard layout.
        (exec "${mod} + SHIFT + code:10" "grim -g \"$(slurp -o)\" - | satty -f -" { })
        (exec "${mod} + SHIFT + code:11" "grim -g \"$(slurp)\" - | satty -f -" { })
        (exec "${mod} + SHIFT + code:12" "grim -g \"$(slurp)\" - | satty -f -" { })
        (exec "Print" "${pkgs.grimblast}/bin/grimblast --freeze copysave area" { })
        (exec "SHIFT + Print" "grim -g \"$(slurp)\" - | satty -f -" { })

        # Desktop tools.
        (exec "SUPER + P" "${monique}/bin/monique" { })
        (exec "SUPER + C" "${pkgs.hyprpicker}/bin/hyprpicker -a" { })
        # Vicinae stores its own history; cliphist stays enabled during the
        # trial so its history remains intact and rollback is a bind change.
        (exec "SUPER + V" "${lib.getExe config.programs.vicinae.package} 'vicinae://launch/clipboard/history?toggle=true'" { })
        # Category prefixes keep these where the overlay used to file them
        # by their arguments, which a Lua bind no longer exposes to it.
        (bind "SUPER + W" (execDsp "${pkgs.systemd}/bin/systemctl --user start gui-wallpaper.service")
          "[System] run systemctl" { })
        (bind "${mod} + code:19" (execDsp "${lib.getExe config.programs.vicinae.package} cmd launch '@rastsislaux/vicinae-extension-pulseaudio-0:outputDevices'")
          "[Media] run vicinae" { })
      ] ++ workspaceBinds ++ [
        # Volume and brightness repeat while the keys are held.
        (bind "SUPER + M" (execDsp "${pkgs.wireplumber}/bin/wpctl set-volume -l 1.4 @DEFAULT_AUDIO_SINK@ 5%+")
          "[Media] run wpctl" repeatLocked)
        (bind "SUPER + SHIFT + M" (execDsp "${pkgs.wireplumber}/bin/wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-")
          "[Media] run wpctl" repeatLocked)
        (exec "XF86AudioMute" "${pkgs.wireplumber}/bin/wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle" repeatLocked)
        (exec "XF86AudioMicMute" "${pkgs.wireplumber}/bin/wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle" repeatLocked)
        (exec "SUPER + I" "${pkgs.brightnessctl}/bin/brightnessctl set 5%+" repeatLocked)
        (exec "SUPER + SHIFT + i" "${pkgs.brightnessctl}/bin/brightnessctl set 5%-" repeatLocked)

        (exec "SUPER + B" "${pkgs.playerctl}/bin/playerctl play-pause" locked)
        (exec "SUPER + N" "${pkgs.playerctl}/bin/playerctl next" locked)
        (exec "SUPER + SHIFT + N" "${pkgs.playerctl}/bin/playerctl previous" locked)
        (exec "switch:on:Lid Switch" "${lidCheck} closed" locked)
        (bind "switch:off:Lid Switch" "hl.dsp.dpms({ action = 'on' })" "dpms on" locked)

        (bind "SUPER + mouse:272" "hl.dsp.window.drag()" "movewindow" mouse)
        (bind "SUPER + mouse:273" "hl.dsp.window.resize()" "resizewindow" mouse)
      ];

      # hy3 registers its dispatchers (hl.plugin.hy3.*) and plugin.hy3.*
      # options only once it has loaded. Hyprland parses the config, loads the
      # plugins hl.plugin.load named, then parses again -- so the first pass,
      # and every --verify-config (which never loads plugins), runs without
      # them. Unguarded, that pass dies at the first hy3 call and skips the
      # rest of the file; behind `if hl.plugin.hy3`, these binds are simply
      # absent until hy3 is there, as the hyprlang ones were.
      usesHy3 = b: lib.hasInfix "hl.plugin.hy3." (lib.elemAt b._args 1).expr;
      hy3Lua = lib.optionalString hy3 ''
        if hl.plugin.hy3 then
          hl.config(${toLua layoutSettings})
        ${lib.concatMapStrings (b: "  hl.bind(${lib.concatMapStringsSep ", " toLua b._args})\n")
          (builtins.filter usesHy3 keybinds)}end
      '';

      startup = cmd: { _args = [ "hyprland.start" (lua "function() hl.exec_cmd(${toLua cmd}) end") ]; };
    in {
      config = lib.mkIf scope.hyprlandEnabled {
        wayland.windowManager.hyprland = {
          enable = true; package = null; portalPackage = null;
          systemd.enable = true; xwayland.enable = true;
          # Hyprland 0.57 reads only hyprland.lua; a hyprland.conf is ignored.
          configType = "lua";
          # Rendered as hl.plugin.load, which Hyprland acts on after every
          # parse -- so a reload loads hy3 into a running session too.
          plugins = lib.optional hy3 hy3Package;
          settings = {
            monitor = { output = ""; mode = "preferred"; position = "auto"; inherit scale; };
            env = map (e: { _args = e; }) [
              [ "QT_QPA_PLATFORM" "wayland;xcb" ] [ "MOZ_ENABLE_WAYLAND" "1" ]
              [ "XCURSOR_THEME" cursorName ] [ "XCURSOR_SIZE" (toString cursorSize) ] ];
            config = {
              general = { gaps_in = 8; gaps_out = 16; border_size = 3; inherit layout; resize_on_border = true; };
              decoration = { rounding = 12; blur = { enabled = true; size = 5; passes = 2; new_optimizations = true; }; };
              animations.enabled = true;
              input = { kb_layout = "ch"; kb_variant = "de_nodeadkeys"; follow_mouse = 1;
                scroll_factor = 0.25;
                touchpad = { natural_scroll = false; disable_while_typing = false; clickfinger_behavior = true;
                  scroll_factor = 0.25; }; };
              misc = { disable_hyprland_logo = true; disable_splash_rendering = true; vrr = 1; force_default_wallpaper = 0; };
            } // lib.optionalAttrs (!hy3) layoutSettings;
            curve = { _args = [ "wind" { type = "bezier"; points = [ [ 0.05 0.9 ] [ 0.1 1.05 ] ]; } ]; };
            animation = [
              { leaf = "windows"; enabled = true; speed = 5; bezier = "wind"; }
              { leaf = "windowsOut"; enabled = true; speed = 5; bezier = "default"; style = "popin 80%"; }
              { leaf = "border"; enabled = true; speed = 10; bezier = "default"; }
              { leaf = "fade"; enabled = true; speed = 5; bezier = "default"; }
              { leaf = "workspaces"; enabled = true; speed = 5; bezier = "default"; } ];
            window_rule = [ { match.class = ".*"; suppress_event = "maximize"; }
              { match.title = "(Authentication Required)"; float = true; stay_focused = true; }
              { match = { class = "^zen$"; initial_title = "^Little Zen$"; }; float = true; }
              { match.class = "^com\\.gabm\\.satty$"; float = true; } ];
            layer_rule = { match.namespace = "^caelestia-.*"; blur = true; ignore_alpha = 0.3; };
            bind = builtins.filter (b: !usesHy3 b) keybinds;
            on = [ (startup lidInhibit) ];
          };
          # Files written outside the store at runtime: the matugen palette, the
          # groupbar mode (dwindle only) and Monique's monitor layout. Last, so a
          # missing one -- it stops the config at that line -- costs nothing
          # above it; _theming.nix seeds them anyway.
          extraConfig = hy3Lua + lib.concatMapStrings (f: "require(${toLua f})\n")
            ([ generated.hypr ] ++ lib.optional (!hy3) groupbarMode ++ [ monitorsLua ]);
        };
        programs.hyprlock = {
          enable = true;
          settings = {
            source = [ generated.hyprlock ];
            general.hide_cursor = true;
            background = [ { path = "screenshot"; blur_passes = 3; blur_size = 8; } ];
            input-field = [ { size = "300, 50"; outline_thickness = 2; dots_center = true;
              outer_color = "$lockAccent"; inner_color = "$lockInner"; font_color = "$lockForeground";
              fail_color = "$lockError"; placeholder_text = ""; position = "0, -40";
              halign = "center"; valign = "center"; } ];
            label = [ { text = "$TIME"; font_size = 64; font_family = "Inter";
              color = "$lockForeground"; position = "0, 120"; halign = "center"; valign = "center"; } ];
          };
        };
        services.hypridle = {
          enable = true;
          settings = {
            general = {
              lock_cmd = "${pkgs.procps}/bin/pidof hyprlock || ${pkgs.hyprlock}/bin/hyprlock";
              before_sleep_cmd = "${pkgs.systemd}/bin/loginctl lock-session";
              after_sleep_cmd = dpmsAll "on";
            };
            listener = [
              { timeout = 300; on-timeout = "${pkgs.brightnessctl}/bin/brightnessctl -s set 10%";
                on-resume = "${pkgs.brightnessctl}/bin/brightnessctl -r"; }
              { timeout = 600; on-timeout = "${pkgs.systemd}/bin/loginctl lock-session"; }
              { timeout = 900; on-timeout = dpmsAll "off"; on-resume = dpmsAll "on"; }
            ];
          };
        };
      };
    };
in {
  flake.homeModules.hyprland-session = homeModule;
  flake.nixosModules.hyprland = { config, pkgs, lib, noughtyLib, ... }:
    let enabled = noughtyLib.hostHasTag "hyprland"; in {
      config = lib.mkIf (enabled && config.noughty.host.is.nixosDesktop) {
        programs.hyprland = { enable = true; withUWSM = false; xwayland.enable = true; };
        environment.systemPackages = [
          inputs.screenening.packages.${pkgs.stdenv.hostPlatform.system}.default
        ];
        programs.hyprlock.enable = true;
        security.pam.services.hyprlock = { }; security.polkit.enable = true;
        fonts.packages = with pkgs; [ nerd-fonts.jetbrains-mono nerd-fonts.symbols-only
          font-awesome inter noto-fonts noto-fonts-cjk-sans noto-fonts-color-emoji ];
      };
    };
}
