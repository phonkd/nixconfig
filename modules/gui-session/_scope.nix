# Shared `let` (as a `rec` attrset) for the Linux GUI session, minus the
# colour machinery in _matugen.nix. _home.nix imports it once and hands the
# result to every section as `scope`; each section `inherit`s only the names
# it uses.
#
# _matugen.nix never reads this file, kept one-way on purpose: `generated`,
# `groupbarMode` and `toggleGroupbarMode` live here rather than there, even
# though they look like colour machinery, to avoid a fixpoint between the
# two files.
{
  config,
  lib,
  pkgs,
  self,
  inputs,
  osConfig,
}:
rec {
  hostTags = osConfig.noughty.host.tags or [ ];
  enabled = osConfig == null || osConfig.noughty.host.is.nixosDesktop;
  hyprlandEnabled = osConfig == null || builtins.elem "hyprland" hostTags;

  cursorName = "Bibata-Modern-Classic";
  cursorSize = 24;

  wallpaperDir = "/home/phonkd/Downloads/Walls";
  wallpaperInterval = 300;
  colorMode = "dark";
  colorScheme = "scheme-tonal-spot";
  scale = "1";

  layout = "hy3";
  hy3 = layout == "hy3";

  # From nixpkgs, NOT hy3's own flake input: pkgs.hyprlandPlugins.hy3 is built
  # against pkgs.hyprland, while following hy3's README and adding a
  # `hyprland.follows` flake input would build it against this flake's
  # Hyprland master instead. Hyprland refuses to load a plugin built against
  # a different commit -- silently, so that path yields a plugin that never
  # loads.
  hy3Package = pkgs.hyprlandPlugins.hy3;

  # Absolute: commands the compositor starts (binds, `hl.exec_cmd`) don't run
  # under a login shell, so nothing guarantees the user profile is on PATH.
  hyprctl = "${pkgs.hyprland}/bin/hyprctl";

  # -- Lua -----------------------------------------------------------------
  #
  # Hyprland 0.57 reads only hyprland.lua. Home Manager renders each
  # `settings` attr as `hl.<name>(...)`, spreading an `_args` list into
  # arguments and pasting `lua` values in as raw expressions.
  lua = lib.generators.mkLuaInline;
  toLua = lib.generators.toLua { multiline = false; };

  # One `hl.bind`. `dsp` is a Lua dispatcher expression. `desc` is what
  # hypr-whichkey lists: `hyprctl binds` shows a Lua dispatcher as an opaque
  # object, not hyprlang's "dispatcher arg", so each bind carries the label
  # the overlay used to derive from that.
  bind = keys: dsp: desc: opts: {
    _args = [
      keys
      (lua dsp)
      ({ description = desc; } // opts)
    ];
  };
  execDsp = cmd: "hl.dsp.exec_cmd(${toLua cmd})";
  # The overlay's label for an exec was "run" and the program's file name.
  exec = keys: cmd: bind keys (execDsp cmd) "run ${baseNameOf (lib.head (lib.splitString " " cmd))}";

  # hy3's dispatchers are Lua functions it registers under hl.plugin.hy3 when
  # it loads; hyprland.nix keeps binds that use them behind a guard.
  hy3Dsp = fn: args: "hl.plugin.hy3.${fn}(${lib.concatMapStringsSep ", " toLua args})";

  # hy3 replaces the dispatchers that need to understand its tree; the stock
  # ones still exist under hy3 but act on Hyprland's own layout notion, so an
  # unswapped one misbehaves in ways that look like bugs. `dispatch` is the
  # hyprlang name, kept for the whichkey labels.
  dispatch = name: if hy3 then "hy3:${name}" else name;
  focusDsp =
    dir: if hy3 then hy3Dsp "move_focus" [ dir ] else "hl.dsp.focus({ direction = ${toLua dir} })";
  closeDsp = if hy3 then hy3Dsp "kill_active" [ ] else "hl.dsp.window.close()";
  # hy3's leaves focus where it is; the stock one follows the window.
  moveToWorkspaceDsp =
    ws:
    if hy3 then
      hy3Dsp "move_to_workspace" [ ws ]
    else
      "hl.dsp.window.move({ workspace = ${toLua ws} })";

  # The one move that differs beyond the swap: the dwindle side also moves in
  # and out of native tab groups (`group_aware`, hyprlang's
  # `movewindoworgroup`), and hy3 has no such variant since its move_window
  # is already tree-aware.
  moveWindowDispatch = if hy3 then "hy3:movewindow" else "movewindoworgroup";
  moveWindowDsp =
    dir:
    if hy3 then
      hy3Dsp "move_window" [ dir ]
    else
      "hl.dsp.window.move({ direction = ${toLua dir}, group_aware = true })";

  # Layout-specific settings: hl.config for dwindle, hy3's plugin.hy3 block
  # (applied behind the hy3 guard in hyprland.nix) for hy3. Deliberately a
  # plain `if`, not `lib.mkIf`: Home Manager's `settings` option is a value
  # type, not a submodule, so a nested mkIf would reach the Lua renderer as a
  # literal `_type = "if"` attrset instead of being resolved.
  layoutSettings =
    if hy3 then
      {
        # Keys taken from the plugin binary's own option strings
        # (`strings libhy3.so | grep plugin:hy3`), not the README -- see the
        # `radius`/`rounding` note below.
        plugin.hy3 = {
          # Smaller than hy3's default of 10: it stacks on top of
          # general:gaps_in (8).
          group_inset = 6;

          tabs = {
            height = 20;
            padding = 6;
            # `radius`, not `rounding` -- hy3 does not follow Hyprland's own
            # `decoration:rounding` spelling.
            radius = 6;
            border_width = 2;
            render_text = true;
            text_font = "JetBrainsMono Nerd Font";
            text_height = 11;

            # `colors` deliberately absent, as in `general`/`group` below:
            # the palette is re-derived from the wallpaper by the required
            # matugen file, so an empty one (no wallpaper readable yet)
            # leaves hy3 on its own defaults.
          };

          autotile = {
            # hy3 defaults this off (fully manual splits, strict i3). On,
            # with triggers meaning "only auto-split a node already big
            # enough to be worth splitting".
            enable = true;
            trigger_width = 800;
            trigger_height = 500;
          };
        };
      }
    else
      {
        dwindle = {
          # No `pseudotile`: Hyprland 0.55 dropped it as a config option
          # (hard error if set). Pseudotiling is still there as the
          # `pseudo` dispatcher.
          preserve_split = true;
        };

        # Tabbed / stacked groups -- AeroSpace's accordion. No plugin: hy3
        # would give the full i3 tree, but it's an ABI-coupled plugin
        # rebuilt every Hyprland bump, more than this needs.
        #
        # Colours deliberately absent here too -- re-derived from the
        # wallpaper by the required matugen file.
        group = {
          # Hyprland's default is ON; wrong for AeroSpace parity, since it
          # silently swallows every new window into the focused group.
          # Grouping should only happen when asked for.
          auto_group = false;

          groupbar = {
            enabled = true;
            # `stacked` deliberately NOT set here -- owned by the required
            # groupbarMode file so the toggle keybind can rewrite it; set in
            # both, whichever hl.config ran last would decide.
            height = 20;
            font_family = "JetBrainsMono Nerd Font";
            font_size = 11;
          };
        };

        binds = {
          # Makes alt-h/j/k/l cycle the group's own windows first before
          # leaving it -- off (the default), focus skips past the group's
          # other tabs entirely.
          movefocus_cycles_groupfirst = true;
        };
      };

  # Group / split bindings. alt-comma is AeroSpace's `layout accordion` under
  # both layouts; hy3 adds the rest of the i3 tree. Letters rather than
  # AeroSpace's literal punctuation (alt-slash) -- on this ch/de_nodeadkeys
  # keyboard `/` is Shift+7 (see the screenshot binds' code:-vs-keysym note).
  groupBinds =
    if hy3 then
      [
        # Fold the focused node into a tab group, and back out again.
        (bind "${mod} + COMMA" (hy3Dsp "change_group" [ "toggletab" ]) "hy3:changegroup toggletab" { })
        # Reused for the other half of AeroSpace's pair since hy3 has no
        # stacked mode: flip the split axis (AeroSpace's alt-slash).
        (bind "${mod} + SHIFT + COMMA" (hy3Dsp "change_group" [ "opposite" ]) "hy3:changegroup opposite" { })
        # i3's `split h` / `split v`.
        (bind "${mod} + N" (hy3Dsp "make_group" [ "h" ]) "hy3:makegroup h" { })
        (bind "${mod} + SHIFT + N" (hy3Dsp "make_group" [ "v" ]) "hy3:makegroup v" { })
        # i3's `focus parent` / `focus child`.
        (bind "${mod} + P" (hy3Dsp "change_focus" [ "raise" ]) "hy3:changefocus raise" { })
        (bind "${mod} + SHIFT + P" (hy3Dsp "change_focus" [ "lower" ]) "hy3:changefocus lower" { })
        # Cycle tabs within a group -- under dwindle this is
        # binds:movefocus_cycles_groupfirst on alt-h/l, but hy3 has no
        # equivalent option.
        (bind "SUPER + Tab" (hy3Dsp "focus_tab" [ { direction = "r"; } ]) "hy3:focustab r" { })
        (bind "SUPER + SHIFT + Tab" (hy3Dsp "focus_tab" [ { direction = "l"; } ]) "hy3:focustab l" { })
        # Temporarily grow a node over its siblings, and back.
        (bind "${mod} + CTRL + X" (hy3Dsp "expand" [ "expand" ]) "hy3:expand expand" { })
        (bind "${mod} + SHIFT + X" (hy3Dsp "expand" [ "base" ]) "hy3:expand base" { })
      ]
    else
      [
        # alt-comma = group / ungroup (AeroSpace's `layout accordion`);
        # alt-h/l walks the tabs (movefocus_cycles_groupfirst above).
        (bind "${mod} + COMMA" "hl.dsp.group.toggle()" "togglegroup" { })
        # alt-shift-comma = flip tabbed/stacked. An exec, not a dispatcher --
        # Hyprland has none for it -- see toggleGroupbarMode for why the
        # mode also has to be written to a file.
        (exec "${mod} + SHIFT + COMMA" "${toggleGroupbarMode}" { })
      ];

  cfgHome = config.xdg.configHome;

  # Inherited from modules/kde.nix (itself AeroSpace's Option-key layout,
  # Option spelled Alt). `mod` is the window-management modifier, including
  # the workspace keys below.
  #
  # On Linux, Alt+<letter> also reaches Qt/GTK menu bars, and a compositor
  # bind wins over the focused app.
  mod = "ALT";

  # Three groups of letter keys: QWE = 1..3, ASD = 4..6, UIO = 7..9.
  # This leaves Alt+Shift+1/2/3 available for the screenshot bindings.
  workspaceKeys = [
    "Q"
    "W"
    "E"
    "A"
    "S"
    "D"
    "U"
    "I"
    "O"
  ];

  workspaceBinds = lib.flatten (
    lib.imap1 (
      i: key:
      let
        ws = toString i;
      in
      [
        (bind "${mod} + ${key}" "hl.dsp.focus({ workspace = ${toLua ws} })" "workspace ${ws}" { })
        (bind "${mod} + SHIFT + ${key}" (moveToWorkspaceDsp ws) "${dispatch "movetoworkspace"} ${ws}" { })
      ]
    ) workspaceKeys
  );

  zen = "${inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/zen";
  kitty = "${config.programs.kitty.package}/bin/kitty";

  # perSystem packages rather than inlined `writeShellScript`s, so both are
  # runnable by hand (`nix run .#hypr-sink-switcher`) without a session.
  sinkSwitcher = "${self.packages.${pkgs.stdenv.hostPlatform.system}.hypr-sink-switcher}/bin/hypr-sink-switcher";
  rbwMode = "${self.packages.${pkgs.stdenv.hostPlatform.system}.rofi-rbw-mode}/bin/rofi-rbw-mode";
  hyprWindows = "${self.packages.${pkgs.stdenv.hostPlatform.system}.rofi-hypr-windows}/bin/rofi-hypr-windows";

  # Written by Monique (monitor layout + workspace assignments). It writes
  # this Lua file next to the hyprlang monitors.conf unless its
  # `hypr_config_format` setting is changed from the default ("both").
  monitorsLua = "${cfgHome}/hypr/monitors.lua";

  # Where each matugen template lands, under $XDG_CONFIG_HOME so the files
  # survive a reboot and a first login has something to read (see the
  # seeding activation script in _theming.nix).
  generated = {
    # Under stateHome, not configHome: Caelestia's utils/Paths.qml resolves
    # `state` to $XDG_STATE_HOME/caelestia.
    caelestia = "${config.xdg.stateHome}/caelestia/scheme.json";
    rofi = "${cfgHome}/rofi/colors.rasi";
    gtk3 = "${cfgHome}/gtk-3.0/colors.css";
    gtk4 = "${cfgHome}/gtk-4.0/colors.css";
  }
  // lib.optionalAttrs hyprlandEnabled {
    hypr = "${cfgHome}/hypr/colors.lua";
    hyprlock = "${cfgHome}/hypr/hyprlock-colors.conf";
  };

  # Deliberately not in `generated` above: that's matugen's output, rewritten
  # every rotation, while this is user state (groupbar orientation) that
  # only the toggle keybind writes.
  #
  # Has to be a required file rather than only a live `hyprctl eval`: the
  # wallpaper timer's `hyprctl reload` (every wallpaperInterval seconds)
  # resets runtime changes, so an eval-only mode would revert itself within
  # minutes. Required, it survives -- reload re-reads it.
  groupbarMode = "${cfgHome}/hypr/groupbar-mode.lua";
  groupbarModeLua = stacked: "hl.config({ group = { groupbar = { stacked = ${stacked} } } })";

  # Flip the groupbar between tabbed and stacked -- Hyprland has one knob for
  # both (`group.groupbar.stacked`), hence a toggle rather than two
  # dispatchers.
  #
  # State is read back from the file rather than `hyprctl getoption`, to
  # stay honest about what survives the next reload. Written *and* set live:
  # writing alone wouldn't show up until the next reload (up to
  # wallpaperInterval away), and setting alone wouldn't survive it.
  toggleGroupbarMode = pkgs.writeShellScript "hyprland-groupbar-mode" ''
    set -eu
    if ${pkgs.gnugrep}/bin/grep -qs 'stacked = true' ${lib.escapeShellArg groupbarMode}; then
      next=false
    else
      next=true
    fi
    ${pkgs.coreutils}/bin/mkdir -p "$(${pkgs.coreutils}/bin/dirname ${lib.escapeShellArg groupbarMode})"
    ${pkgs.coreutils}/bin/printf '%s\n' "${groupbarModeLua "$next"}" \
      > ${lib.escapeShellArg groupbarMode}
    ${hyprctl} eval "${groupbarModeLua "$next"}" >/dev/null
  '';
}
