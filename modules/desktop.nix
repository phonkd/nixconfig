{
  self,
  inputs,
  config,
  pkgs,
  ...
}:

{
  flake.homeModules.desktop =
    { config, pkgs, lib, ... }:
    let
      # TEMPORARY: Discord from unstable. 1.0.171 dropped the legacy module
      # updater, so 26.11's package dies with "Cannot find module
      # 'discord_desktop_core'" (nixpkgs#587050). Fixed by #596428, backported
      # to release-26.11 as #602224 (merged 2026-12-16) but not yet in the
      # nixos-26.11 channel at our pin. Once flake.lock's nixpkgs includes
      # it, drop this and use pkgs.discord again.
      discordPkgs = import inputs.nixpkgs-unstable {
        inherit (pkgs.stdenv.hostPlatform) system;
        config.allowUnfreePredicate =
          pkg:
          builtins.elem (lib.getName pkg) [
            "discord"
            "discord-unwrapped"
          ];
      };
    in
    {
      home.packages = with pkgs; [
        nicotine-plus
        localsend
        (discordPkgs.discord.override {
          #withOpenASAR = true;
          # Needs vencord >= 1.15.16: 1.15.13 crashed on Discord's Nov 2026 web
          # build ("i.A is not a constructor") and looped the client at startup.
          withVencord = true;
        })
        scrcpy
        nvtopPackages.full
        cool-retro-term
        yubikey-manager
        wireguard-tools
      ];
      xdg.enable = true;
      #news.display = "silent";
      programs.nix-index.enableZshIntegration = true;
      programs.home-manager.enable = true;

      # Homelab Grafana MCP for coding agents, next to the work repo's
      # `grafana` (bedag) server. Reached over the tailnet (grafana.phonkd.net
      # resolves to traefik on 100.64.0.5; .phonkd.net is in NO_PROXY, so the
      # work proxy is bypassed). The service-account token comes from sops
      # (`grafana-phonkd-mcp-token` in global-secrets), rendered to
      # ~/.config/mcp/grafana-phonkd.env by homeModules.grafana-phonkd-mcp-secret
      # on hosts with HM sops (z14, Mac).
      programs.mcp = {
        enable = true;
        servers.grafana-phonkd = {
          command = "/bin/sh";
          args = [
            "-c"
            ''
              set -a
              . "$HOME/.config/mcp/grafana-phonkd.env" || exit
              set +a
              export GRAFANA_URL=https://grafana.phonkd.net
              exec ${pkgs.mcp-grafana}/bin/mcp-grafana --transport stdio
            ''
          ];
        };
      };
      home.file.".kimi-code/mcp.json".source = config.xdg.configFile."mcp/mcp.json".source;
      programs.claude-code = {
        enable = true;
        package = null;
        enableMcpIntegration = true;
      };
    };
  # Needs sops-nix's HM module + an age key; imported per host (z14, Mac).
  flake.homeModules.grafana-phonkd-mcp-secret =
    { config, ... }:
    {
      sops.defaultSopsFile = ./homelab/global-secrets/secret.yaml;
      sops.secrets.grafana-phonkd-mcp-token = { };
      sops.templates."grafana-phonkd-mcp.env" = {
        path = "${config.xdg.configHome}/mcp/grafana-phonkd.env";
        content = ''
          GRAFANA_SERVICE_ACCOUNT_TOKEN=${config.sops.placeholder.grafana-phonkd-mcp-token}
        '';
      };
    };
  flake.homeModules.desktop-nixos-specific =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      unstable = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system};
      # GUI Ghidra from rea-flake's nixpkgs, so it matches the 12.1.x that REA uses.
      ghidra = inputs.rea-flake.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.ghidra;
      # Android/APK decompilation bridge for REA; the exact release REA audits.
      jadxMcpJar = pkgs.fetchurl {
        url = "https://github.com/1013503897/jadx-headless-mcp/releases/download/v0.7.1/jadx-headless-mcp-0.7.1-all.jar";
        sha256 = "6e5eacf500b64292bfb73c49797c1958f6ee44646e43e868039ae7feb573ff75";
      };
    in
    {
      imports = [ inputs.rea-flake.homeManagerModules.default ];
      programs.rea.enable = true;

      # REA MCP server declaration, picked up by Claude Code and opencode through
      # programs.mcp when enabled. The rea wrapper already defaults
      # GHIDRA_INSTALL_DIR/JAVA_HOME to Ghidra 12.1 + JDK 21.
      # Keep the large tool catalog out of agent contexts unless explicitly enabled.
      programs.mcp = {
        enable = true;
        servers.rea = {
          command = lib.getExe config.programs.rea.package;
          args = [ "mcp" ];
          env.REA_JADX_MCP_JAR = "${jadxMcpJar}";
          enabled = false;
        };
      };
      programs.claude-code.enableMcpIntegration = true;

      services.easyeffects.enable = true;
      home.packages = with pkgs; [
        dracula-theme
        yt-dlp
        # Visual disk-usage analyzer -- "squirreldisk" is dead weight in nixpkgs
        # (unfree, marked broken, dropped from unstable); maintained stand-in.
        qdirstat
        # Daily-updated agent apps from llm-agents.nix (see flake.nix).
        inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code
        ghidra
        unstable.jdk21
      ];
      qt = {
        enable = true;
        platformTheme.name = "gtk3";
        style.name = "breeze";
      };

      # GTK configuration
      gtk = {
        enable = true;
        # Nothing writes ~/.gtkrc-2.0 out-of-band anymore, but its content is
        # fully generated below either way, so there's nothing worth backing up.
        gtk2.force = true;
        # mkDefault throughout so a host or session module can replace the whole
        # look without mkForce.
        theme = lib.mkDefault {
          package = pkgs.nordic;
          name = "Nordic-darker";
        };
        iconTheme = lib.mkDefault {
          package = pkgs.kora-icon-theme;
          name = "kora-pgrey";
        };
        gtk3.extraConfig = {
          "gtk-application-prefer-dark-theme" = lib.mkDefault 1;
        };
        gtk4.extraConfig = {
          "gtk-application-prefer-dark-theme" = lib.mkDefault 1;
        };
      };

      # The GTK4 line above is not enough on its own: libadwaita (EasyEffects and
      # every other libadwaita app) ignores `gtk-application-prefer-dark-theme`
      # and instead takes light-vs-dark from AdwStyleManager, which follows the
      # XDG portal's `org.freedesktop.appearance color-scheme` -- exactly this
      # dconf key. Unset means libadwaita loads its light stylesheet, so
      # card/sidebar/dialog bg colors stay white on an otherwise dark window --
      # "some apps are in light mode". Also read by modules/gui-session/_matugen.nix
      # as `declaredColorScheme` and restored when the session stops.
      dconf.settings."org/gnome/desktop/interface".color-scheme =
        lib.mkDefault "prefer-dark";

      # rofi-rbw wraps rbw for its own runtime, but that does not put the rbw
      # CLI on the interactive shell's PATH. Manage rbw here as well so its
      # account/server config exists before rofi-rbw first starts, and so the
      # CLI remains available for login, sync, and troubleshooting.
      programs.rbw = {
        enable = true;
        settings = {
          email = "enst18.12@gmail.com";
          base_url = "https://vw.w.phonkd.net";
          pinentry = pkgs.pinentry-gnome3;
        };
      };

      programs.thunderbird.enable = true;
    };
  flake.nixosModules.desktop =
    {
      pkgs,
      lib,
      config,
      inputs,
      ...
    }:
    let
      # Desktop environment name comes from the registry (noughty.host.desktop);
      # this module is the single place mapping it onto GDM/SDDM etc.
      de = config.noughty.host.desktop;
      # Local desktop rebuilds use --impure. Follow published releases only;
      # a cached release response must never downgrade the locked package.
      underplayDesktop =
        let
          pinned = import inputs.underplay { inherit pkgs; };
          release = builtins.fromJSON (
            builtins.readFile (
              builtins.fetchurl "https://git.home.phonkd.net/api/v1/repos/phonkd/underplay/releases/latest"
            )
          );
          latest = builtins.fetchGit {
            url = "https://git.home.phonkd.net/phonkd/underplay.git";
            ref = "refs/tags/${release.tag_name}";
            rev = release.target_commitish;
          };
        in
        if
          lib.inPureEvalMode
          || builtins.getEnv "UNDERPLAY_PINNED" == "1"
          || release.draft
          || release.prerelease
          || builtins.match "v[0-9]+\\.[0-9]+\\.[0-9]+" release.tag_name == null
          || !lib.versionOlder pinned.version (lib.removePrefix "v" release.tag_name)
        then
          pinned
        else
          import latest { inherit pkgs; };
      # This package set has its own license policy; allow only Spotify.
      spotifyPkgs = import inputs.nixpkgs-unstable {
        inherit (pkgs.stdenv.hostPlatform) system;
        config.allowUnfreePredicate = pkg: lib.getName pkg == "spotify";
      };
      spotifastVersion = "0.19.0";
      spotifastSrc = pkgs.fetchurl {
        url = "https://github.com/crmne/spotifast/releases/download/v${spotifastVersion}/spotifast-${spotifastVersion}-x86_64.AppImage";
        hash = "sha256-H9EFRIUmNNP5bwqhJdOGdXogfVPNFxsa4PzffyeYiFs=";
      };
      spotifastExtracted = pkgs.appimageTools.extract {
        pname = "spotifast";
        version = spotifastVersion;
        src = spotifastSrc;
      };
      spotifast = pkgs.appimageTools.wrapType2 {
        pname = "spotifast";
        version = spotifastVersion;
        src = spotifastSrc;
        runScript = "appimage-exec.sh -w ${spotifastExtracted} --";
        extraPkgs = ps: with ps; [
          alsa-lib
          pipewire
          stdenv.cc.cc.lib
        ];
        extraInstallCommands = ''
          install -Dm444 ${spotifastExtracted}/spotifast.desktop \
            $out/share/applications/spotifast.desktop
          install -Dm444 ${spotifastExtracted}/spotifast.svg \
            $out/share/icons/hicolor/scalable/apps/spotifast.svg
        '';
      };
      betterbirdProfiles = {
        z14 = "18ry4efv.default-default";
        blac = "i7u9sccx.default-default";
      };
      betterbirdProfile = betterbirdProfiles.${config.noughty.host.name} or null;
    in
    lib.mkIf config.noughty.host.is.nixosDesktop {
      # Prebuilt daily agent packages; without this Nix builds their unstable
      # toolchain from source.
      nix.settings = {
        extra-substituters = [ "https://cache.numtide.com" ];
        extra-trusted-public-keys = [
          "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
        ];
      };
      home-manager.users.phonkd.home.file = lib.mkIf (betterbirdProfile != null) {
        ".var/app/eu.betterbird.Betterbird/.thunderbird/${betterbirdProfile}/user.js".text =
          builtins.readFile (inputs.betterbird-theme + "/theme/user.js")
          + lib.optionalString config.noughty.proxy.enable ''

            // Work login must use the external endpoint, bypassing Bedag's proxy rules.
            user_pref("network.proxy.type", 0);
          '';
        ".var/app/eu.betterbird.Betterbird/.thunderbird/${betterbirdProfile}/chrome/userChrome.css".source =
          inputs.betterbird-theme + "/theme/userChrome.css";
      };
      # Home Manager links profile files into /nix/store; Betterbird's Flatpak
      # needs read access there to follow the links.
      services.flatpak.overrides = lib.mkIf (betterbirdProfile != null) {
        "eu.betterbird.Betterbird" = {
          Context.filesystems = [ "/nix/store:ro" ];
        };
      };

      # --- Desktop environment selection (driven by registry) ----------
      services.xserver.enable = true;
      services.displayManager.gdm.enable = lib.mkIf (de == "gnome") true;
      services.desktopManager.gnome.enable = lib.mkIf (de == "gnome") true;

      # Hyprland desktops: greetd + tuigreet (text UI on VT1; SDDM drew no
      # cursor without KDE). Session picker on F3.
      services.greetd = lib.mkIf (de == "hyprland") {
        enable = true;
        # Sends the unit's stderr to the journal and gives it /dev/tty1 properly
        # (TTYPath + TTYReset + TTYVTDisallocate) instead of boot chatter
        # scribbling over tuigreet's direct VT draw.
        useTextGreeter = true;
        settings.default_session.command = lib.concatStringsSep " " [
          (lib.getExe pkgs.tuigreet)
          "--time"
          # Prefill the last user *and* reselect the session they last picked,
          # so the everyday case is: type password, Enter.
          "--remember"
          "--remember-user-session"
          "--asterisks"
          # tuigreet's default is the FHS /usr/share path.
          "--sessions ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions"
        ];
      };
      # mkDefault so a host can still opt out of the boot splash.
      boot.plymouth.enable = lib.mkIf (de == "hyprland") (lib.mkDefault true);

      # --- Quiet boot ---------------------------------------------------
      # Desktops boot behind Plymouth, so kernel/udev/stage-1 chatter just
      # flickers past the splash. Deliberately NOT applied to servers: when one
      # of those fails to come up, the verbose console is the entire diagnosis.
      # `loglevel=` and `splash` are already emitted by boot.consoleLogLevel and
      # boot.plymouth respectively -- writing either here would duplicate it.
      boot.kernelParams = [
        "quiet"
        "udev.log_level=3"
      ];
      # 3 = KERN_ERR, not upstream's 0: silences boot narration but still lets a
      # real error reach the console; also becomes the runtime dmesg sysctl.
      boot.consoleLogLevel = 3;

      # --- Shared Linux-desktop baseline (was duplicated per host) ------
      networking.networkmanager.enable = true;
      # Connect networking without holding up desktop boot.
      systemd.services.NetworkManager-wait-online.enable = false;
      systemd.services.tailscaled-autoconnect.serviceConfig = {
        Type = lib.mkForce "simple";
        NotifyAccess = "all";
      };
      networking.nameservers = [
        "192.168.3.201"
        "1.1.1.1"
      ];
      hardware.bluetooth.enable = true;
      programs.steam.enable = true;
      services.hardware.bolt.enable = true;
      services.gvfs.enable = true;
      # Nautilus uses Sushi for Finder-style previews of the selection on Space.
      services.gnome.sushi.enable = true;

      # --- Desktop baseline (no DE provides these) -----------------------
      # upower: battery/AC state on D-Bus, read by the status bar.
      services.upower.enable = lib.mkDefault true;
      # power-profiles-daemon: the performance/balanced/power-saver switch.
      # tlp stays off everywhere; the two fight over the same CPU governor.
      services.power-profiles-daemon.enable = lib.mkDefault true;
      # A Secret Service (org.freedesktop.secrets) -- the ProtonVPN app below
      # needs one to own for its login token. gnome-keyring is the DE-agnostic
      # implementation; the PAM line unlocks it with the password already typed
      # at greetd, rather than prompting a second time.
      services.gnome.gnome-keyring.enable = true;
      # pinentry-gnome3 uses GCR's Secret Exchange dialog for rbw unlocks.
      services.dbus.packages = [ pkgs.gcr_3 ];
      security.pam.services.greetd.enableGnomeKeyring = true;
      users.users.phonkd.extraGroups = [
        "dialout"
        # "wheel" must stay declared: NixOS resets a declarative user's
        # groups to exactly extraGroups on rebuild, so dropping it loses sudo.
        "wheel"
        # Required by the ProtonVPN app (below), which drives NetworkManager:
        # NixOS' NM polkit rule grants control only to members of this group,
        # so without it the app cannot bring its own connection up.
        "networkmanager"
      ];
      # Debounce quirk for the shared USB mouse used on both machines.
      environment.etc."libinput/local-overrides.quirks".text = ''
        [Company Mouse Debounce Override]
        MatchName=*COMPANY*USB*Device*
        ModelBouncingKeys=1
      '';

      programs.dconf.enable = true;
      users.users.phonkd.packages = with pkgs; [
        inputs.zen-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
        gst_all_1.gstreamer
        gst_all_1.gst-plugins-base
        gst_all_1.gst-plugins-good
        gst_all_1.gst-plugins-bad
        gst_all_1.gst-plugins-ugly
        gst_all_1.gst-libav
        terraform
        #unstable.waybar-lyric
        google-chrome
        obs-studio
        vlc
        wireguard-tools
        # ProtonVPN — for untrusted/public wifi. The official GTK client (tray
        # icon, server picker, kill switch, NetShield), unlike 203's declarative
        # wg-quick tunnel: here you want to pick a nearby country on the spot,
        # which is runtime state. Needs the "networkmanager" group above (drives
        # NM) and the gnome-keyring Secret Service above (login token). Nothing
        # connects until you click it.
        proton-vpn
        # Tray applet for tailscale — its exit-node picker is how the 201-mono
        # exit node gets toggled by hand; equivalent to `tailscale set
        # --exit-node=201-mono` / `--exit-node=` from a shell (--operator=phonkd
        # in modules/tailnet.nix lets both do it without sudo).
        trayscale
        exfat
        # Stable 1.2.90.451 causes heavy split-lock trapping on z14.
        spotifyPkgs.spotify
        spotifast
        underplayDesktop
        ipcalc
        virt-viewer
        home-manager
        dnsutils
        nordic
        zsh
        playerctl
        pavucontrol
        nautilus
        compose2nix
        winbox4
        # Stable uses EOL Electron 40; unstable ships WinBoat with Electron 43.
        # Includes Compose and FreeRDP; uses Podman from modules/containers.nix.
        inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.winboat
        moonlight-qt
        ookla-speedtest
        iperf3
        iftop
        alacritty-graphics
        virt-viewer
        usbutils
        cava
        pulseaudio
        roomeqwizard
        warehouse
        rofi-rbw-wayland
        dnsmasq
      ];
      virtualisation.libvirtd.enable = true;
      programs.virt-manager.enable = true;
      networking.firewall.trustedInterfaces = [ "virbr0" ];
      services.flatpak = {
        enable = true;
        packages = [
          {
            appId = "ai.storyteller.wordcraft";
            # Upstream release bundles; keep the checksums in both fields so
            # fetchurl verifies them and nix-flatpak detects version changes.
            sha256 = "f4b74045261cc7e48f4885d35252a1c4a35847b20feb76100ab0b6fd80a9ba31";
            bundle = toString (pkgs.fetchurl {
              url = "https://github.com/storytold/wordcraft/releases/download/v0.22.0-nightly.20261228.52260235729.1.g8f27e9b2081e/wordcraft-0.22.0-nightly.20261228.52260235729.1.g8f27e9b2081e-linux-x86_64.flatpak";
              sha256 = "f4b74045261cc7e48f4885d35252a1c4a35847b20feb76100ab0b6fd80a9ba31";
            });
          }
          {
            appId = "ai.storyteller.gridcraft";
            sha256 = "ffa8312da0e77119b3d5d7ccab3a36290b1a354281e8a85d8ad99173392dd532";
            bundle = toString (pkgs.fetchurl {
              url = "https://github.com/storytold/gridcraft/releases/download/v0.20.0-nightly.20261229.52442841470.1.g0b81913c105f/gridcraft-0.20.0-nightly.20261229.52442841470.1.g0b81913c105f-linux-x86_64.flatpak";
              sha256 = "ffa8312da0e77119b3d5d7ccab3a36290b1a354281e8a85d8ad99173392dd532";
            });
          }
          {
            appId = "ai.storyteller.deckcraft";
            sha256 = "498e807ed29b01ae3e09018c500128f9351726d3845ba9cd97138a662ed882b9";
            bundle = toString (pkgs.fetchurl {
              url = "https://github.com/storytold/deckcraft/releases/download/v0.21.0-nightly.20261229.52422558183.1.g4daa5f9d6bdd/deckcraft-0.21.0-nightly.20261229.52422558183.1.g4daa5f9d6bdd-linux-x86_64.flatpak";
              sha256 = "498e807ed29b01ae3e09018c500128f9351726d3845ba9cd97138a662ed882b9";
            });
          }
        ];
        remotes = [
          {
            name = "flathub";
            location = "https://dl.flathub.org/repo/flathub.flatpakrepo";
          }
        ];
        update.auto.enable = true;
      };
      xdg.portal.enable = true;
      services.pulseaudio.enable = false;
      security.rtkit.enable = true;
      services.pipewire = {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = true;
        pulse.enable = true;
      };

      system.stateVersion = "26.05";

      systemd.tmpfiles.rules = [
        "d /home/phonkd/tmp 0755 phonkd phonkd -"
      ];

      security.polkit.enable = true;

      environment.variables = {
        NIXOS_OZONE_WL = "1";
      };

      hardware.graphics = {
        enable = true;
      };

      environment.systemPackages = [
        # `deploy <host> [branch]` -- the deploy-rs wrapper from
        # modules/deploy.nix. Every NixOS desktop gets it: registry deploy nodes
        # are tailnet IPs and modules/tailnet.nix enrols desktops too, so
        # `deploy 201` resolves from any of them. These are deploy *clients* --
        # deployABLE is `deploy.hostname` in the registry, which no desktop sets.
        # Offload is separate: see `builder-client` next to each desktop in
        # lib/registry.nix.
        self.packages.${pkgs.stdenv.hostPlatform.system}.deploy-cli
      ]
      ++ (with pkgs; [
        sbctl
        slskd
      ]);
    };
  # Self-gating module: imports stay unconditional, but its config block
  # only activates when the host has an NVIDIA GPU. Safe to import into
  # any host -- which is why modules/_builder.nix puts it in alwaysImport.
  flake.nixosModules.nvidia-desktop =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    {
      imports = [ self.nixosModules.desktop ];
      config = lib.mkIf config.noughty.host.gpu.hasNvidia {
        environment.variables.LIBVA_DRIVER_NAME = "nvidia";
        services.xserver.videoDrivers = [ "nvidia" ];
        environment.systemPackages = with pkgs; [
          nvidia-vaapi-driver
        ];
        hardware.graphics = {
          extraPackages = with pkgs; [
            nvidia-vaapi-driver
            libvdpau-va-gl
            libvdpau
          ];
        };
      };
    };
}
