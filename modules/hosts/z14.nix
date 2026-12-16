# Host-specific NixOS config for z14 (ASUS Zenbook 14 UM3406GA), generated via
# lib/registry.nix / modules/builder.nix. Deliberately short: this laptop
# briefly ran the retired g14 (Zephyrus GA401) config as a stopgap but shares
# almost no hardware with it (Radeon 840M iGPU vs that machine's NVIDIA dGPU)
# -- see plans/z14-zenbook.md.
#
# No nixos-hardware profile exists for the UM3406; verified by eval that the
# generic settings it would add (fstrim, enableRedistributableFirmware,
# enable32Bit, amd.updateMicrocode) are already set here or via
# hardware-configuration.nix.
#
# tlp stays off: it and power-profiles-daemon (enabled in modules/desktop.nix)
# fight over the same CPU governor.
{
  self,
  inputs,
  ...
}:
{
  flake.nixosModules.z14 =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      unstableAudio = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system};
      # E requires gaming context for working LE Audio duplex. Keep the
      # opt-in codec patch local to z14 and share it with WirePlumber's SPA loader.
      pipewireGaming = unstableAudio.pipewire.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ../../patches/z14-pipewire-bap-context.patch ];
      });

      # aptX Adaptive for E's playback-only mode (plans/z14-aptx-adaptive.md).
      # Built against the same PipeWire whose aptX plugin it replaces and
      # passes aptX/aptX HD/aptX-LL through to; SPA_PLUGIN_DIR puts it first.
      aptxAdaptive = unstableAudio.callPackage ./_z14-aptx-adaptive.nix { pipewire = pipewireGaming; };
      aptxAdaptiveEnv = {
        SPA_PLUGIN_DIR = "${aptxAdaptive}/lib/spa-0.2:${pipewireGaming}/lib/spa-0.2";
        APTX_ADAPTIVE_SLOT = "aptx";
        APTX_ADAPTIVE_DEFAULT_MODE = "hq";
      };

      # Spotifast v0.12.0: current settings plus src/milkdrop/engine.rs defaults.
      # Share its downloaded presets/textures; seed a writable config so the
      # standalone player's settings UI can still save later adjustments.
      projectMDefaults = pkgs.writeText "projectMSDL.properties" ''
        window.fullscreen = false
        window.width = 920
        window.height = 1142
        projectM.presetPath = /home/phonkd/.config/spotifast/milkdrop
        projectM.texturePath = /home/phonkd/.config/spotifast/milkdrop
        projectM.texturePath.1 = /home/phonkd/.config/spotifast/milkdrop/textures
        projectM.enableSplash = false
        projectM.fps = 60
        projectM.displayDuration = 10
        projectM.transitionDuration = 2.7
        projectM.meshX = 48
        projectM.meshY = 36
        projectM.shuffleEnabled = true
        projectM.presetLocked = false
        projectM.hardCutsEnabled = false
        projectM.aspectCorrectionEnabled = true
      '';

      # The internal mic read "atrocious quality" rather than "quiet" because
      # PipeWire's alsa-card-profile merges ALC294's two capture gain controls
      # (Capture ADC 0..63 @ 0.75dB/step, Mic Boost pre-amp 0..3 @ 10dB/step)
      # into one slider spanning -17.25..+60dB, with unity gain at only ~10%.
      # Measured: ambient room noise alone drove the ADC to peak 0.99997 at
      # 100%, clipping in the analog domain before any encoder sees it. At 0%
      # PipeWire applies a literal x0 multiply -- capture returns all-zero
      # samples, not faint audio.
      #
      # Fix: pin Mic Boost to 0dB (volume = zero) and cap Capture at
      # volume-limit=33 (+7.5dB), leaving a -17.25..+7.5dB slider with unity at
      # ~75%. Measured after: peak 0.016 at 100%, ~49dB lower noise floor, no
      # clipping anywhere on the slider.
      #
      # ACP_PATHS_DIR takes a whole directory, so this copies upstream's mixer
      # paths and rewrites analog-input-mic.conf; both pipewire and
      # wireplumber need it (wireplumber's monitor is what builds the ACP
      # device). The greps are build-time assertions against a PipeWire bump
      # reshaping the file silently.
      acpMixerPaths = pkgs.runCommand "z14-acp-mixer-paths" { } ''
        mkdir -p "$out"
        cp -rL ${config.services.pipewire.package}/share/alsa-card-profile/mixer/paths/. "$out"/
        chmod -R u+w "$out"
        awk '
          /^\[Element /                { sec = $0 }
          sec == "[Element Capture]"   && /^volume = merge$/ { print; print "volume-limit = 33"; next }
          sec == "[Element Mic Boost]" && /^volume = merge$/ { print "volume = zero"; next }
                                       { print }
        ' "$out"/analog-input-mic.conf > "$out"/analog-input-mic.conf.new
        mv "$out"/analog-input-mic.conf.new "$out"/analog-input-mic.conf
        grep -qx 'volume-limit = 33' "$out"/analog-input-mic.conf
        grep -qx 'volume = zero' "$out"/analog-input-mic.conf
      '';
    in
    lib.mkIf (config.noughty.host.name == "z14") {
      home-manager.users.phonkd.imports = [
        self.homeModules.z14-blur-rule
        inputs.sops-nix.homeManagerModules.sops
        self.homeModules.grafana-phonkd-mcp-secret
        { sops.age.keyFile = "/home/phonkd/.config/sops/age/keys.txt"; }
      ];

      # Use a background session process rather than the shared user service.
      home-manager.users.phonkd.services.easyeffects.enable = lib.mkForce false;
      home-manager.users.phonkd.wayland.windowManager.hyprland.settings.exec-once = [
        "${lib.getExe pkgs.easyeffects} --hide-window --service-mode"
      ];

      # Displays blank at 15 minutes; don't then burn through the battery until
      # UPower hibernates at 2%. Caelestia's keep-awake inhibitor covers this too.
      home-manager.users.phonkd.services.hypridle.settings.listener = lib.mkAfter [
        {
          timeout = 1800;
          on-timeout = "${pkgs.systemd}/bin/systemctl suspend";
        }
      ];

      # GPG needs an explicit pinentry path for private-key imports and signing.
      home-manager.users.phonkd.services.gpg-agent.pinentry.package = pkgs.pinentry-curses;

      # Prefer llm-agents' package over upstream's flake: same release, plus
      # smoke tests, disabled self-updates and the existing Numtide binary cache.
      home-manager.users.phonkd.home.packages = [
        pkgs.easyeffects
        inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.kimi-code
      ];

      # Desktop self-updates, so keep its official AppImage outside the Nix store.
      programs.appimage = {
        enable = true;
        binfmt = true;
      };
      home-manager.users.phonkd.xdg.desktopEntries.kimi-code = {
        name = "Kimi Code";
        genericName = "AI Coding Agent";
        icon = "kimi-code";
        exec = "/home/phonkd/Applications/KimiCode-linux-x86_64.AppImage";
        terminal = false;
        categories = [
          "Development"
          "IDE"
        ];
      };

      # projectM 4 matches Spotifast's engine API and fractional fade duration.
      # Esc opens the built-in preset browser/settings. The package has no
      # desktop entry; capture playback through PipeWire's PulseAudio server.
      environment.systemPackages = [
        pkgs.projectm-sdl-cpp
      ];
      systemd.tmpfiles.rules = [
        "d /home/phonkd/.config/projectM 0755 phonkd users -"
        "C /home/phonkd/.config/projectM/projectMSDL.properties 0644 phonkd users - ${projectMDefaults}"
      ];
      home-manager.users.phonkd.xdg.desktopEntries.projectm = {
        name = "projectM";
        genericName = "Music Visualizer";
        comment = "MilkDrop visuals using Spotifast's presets";
        exec = "${pkgs.coreutils}/bin/env SDL_AUDIODRIVER=pulseaudio PULSE_SOURCE=@DEFAULT_MONITOR@ ${pkgs.projectm-sdl-cpp}/bin/projectMSDL";
        terminal = false;
        categories = [ "AudioVideo" "Audio" ];
      };

      # Use Betterbird for mail on this laptop; Owl is its Exchange add-on.
      home-manager.users.phonkd.programs.thunderbird.enable = lib.mkForce false;
      services.flatpak.packages = [
        {
          appId = "eu.betterbird.Betterbird";
          origin = "flathub";
        }
        {
          appId = "org.onlyoffice.desktopeditors";
          origin = "flathub";
        }
      ];

      noughty.proxy.protonReddit.enable = true;
      networking.hostName = "z14";

      # A dedicated launcher for public Wi-Fi sign-in pages. It uses the DHCP
      # resolver and Wi-Fi interface directly, bypassing Tailscale's DNS.
      programs.captive-browser = {
        enable = true;
        interface = "wlp98s0";
      };

      # 20 GiB on the LUKS-backed ext4 root; no separate partition needed.
      swapDevices = [
        {
          device = "/swapfile";
          size = 20 * 1024; # MiB
        }
      ];

      # The YubiKey, straight in a USB-C port, sometimes hangs at power-on and
      # the initrd's USB hub worker retries it for up to ~80 s. Resume has to
      # freeze that worker before loading the image and gives up after the
      # default 20 s ("resume failed (-16)"), so the session was lost and the
      # laptop booted fresh (Dec 7, Dec 16). Give the initrd's resume attempt
      # two minutes; if it still falls through to a normal boot, put the
      # default back so suspend's freezer isn't left waiting that long.
      boot.initrd.systemd.services.systemd-hibernate-resume = {
        preStart = "echo 120000 > /sys/power/pm_freeze_timeout";
        postStop = "echo 20000 > /sys/power/pm_freeze_timeout";
      };

      # limine (not systemd-boot): the g14-stopgap rebuild already installed
      # limine to this disk. No secureBoot -- that's blac's, which has
      # enrolled keys.
      boot.loader.systemd-boot.enable = false;
      boot.loader.limine.enable = true;
      boot.loader.efi.canTouchEfiVariables = true;

      # Track the newest stable kernel rather than the 6.18 LTS default. The
      # Bluetooth patch below is rebased onto 7.3.7 and must follow bumps.
      boot.kernelPackages = pkgs.linuxPackages_latest;

      # nixos-hardware's cpu/amd/pstate.nix would pick "active" for kernel
      # >=6.3 -- lets the CPU scale itself vs acpi-cpufreq.
      boot.kernelParams = [ "amd_pstate=active" ];

      boot.kernelPatches = [
        {
          # Preserve the negotiated SDU limit when the controller uses smaller
          # radio PDUs; otherwise 310-byte LC3 frames fail with EMSGSIZE.
          name = "z14-bluetooth-cis-sdu";
          patch = ../../patches/z14-bluetooth-cis-sdu.patch;
        }
      ];

      # Real ambient light sensor (IIO `als`, HID usage 200041) behind the AMD
      # sensor-fusion hub -- readings sat at a flat 0 because nothing held the
      # device open (in_illuminance_raw only updates once something polls it).
      # iio-sensor-proxy is that consumer, and the D-Bus interface GNOME/KDE
      # auto-brightness both use; nothing here yet acts on the brightness
      # itself -- see plans/auto-brightness-z14.md.
      hardware.sensor.iio.enable = true;

      # The MT7922 supports LE Audio; PipeWire already includes the LC3 codec.
      # Enable BlueZ's experimental interfaces and only the kernel ISO socket
      # feature needed for BAP audio streams.
      hardware.bluetooth.settings.General = {
        Experimental = true;
        KernelExperimental = "6fbaf188-05e0-496a-9885-d6ddfdb4e03e";
      };
      # 5.87 includes BAP endpoint-configuration and ASE control-point fixes;
      # test these alongside the newer PipeWire for E's silent LC3 microphone.
      hardware.bluetooth.package =
        inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.bluez;

      # PipeWire 1.6.9 plus opt-in gaming context for E's working LC3 duplex.
      services.pipewire.package = pipewireGaming;
      # WirePlumber loads the Bluetooth SPA plugins from its linked PipeWire.
      services.pipewire.wireplumber.package =
        (unstableAudio.wireplumber.override { pipewire = pipewireGaming; }).overrideAttrs (old: {
          # Retain device rules before BlueZ negotiates on reconnect (0.5.18 regression).
          patches = (old.patches or [ ]) ++ [ ../../patches/z14-wireplumber-bluez-device-lifetime.patch ];
        });

      # E sounds robotic with the automatic 7.5 ms high-reliability preset.
      # 48_4_1 is listener-tested: 48 kHz stereo, 10 ms, 96 kbit/s per channel.
      # Keep this tested duplex preset; for playback-only pick aptX Adaptive
      # (or AAC, which E caps at 192 kbit/s) in pavucontrol.
      services.pipewire.wireplumber.extraConfig."90-e-lc3" = {
        "wireplumber.settings"."bluetooth.autoswitch-to-headset-profile" = false;
        "monitor.bluez.rules" = [
          {
            matches = [ { "device.name" = "bluez_card.E4_58_BC_BE_26_6A"; } ];
            actions.update-props = {
              # Connect both audio bearers so pavucontrol offers AAC and LC3
              # duplex after reconnecting, without manual ConnectProfile calls.
              "bluez5.auto-connect" = [ "a2dp_sink" "bap_sink" "bap_source" ];
              "bluez5.bap.preset" = "48_4_1";
              # Same context and CIG in both directions: 240-byte stereo out,
              # 120-byte mono in. Conversational context produced silent RX.
              "bluez5.bap.context" = 8;
              "bluez5.bap.cig" = 2;
              "bluez5.bap.force-target-latency" = "low-latency";
            };
          }
        ];
      };

      # CPU temperature. This Ryzen AI 7 445 (family 1Ah model 68h) has a
      # data-fabric F3 device 1022:114b that no k10temp knows yet -- not 6.18,
      # not upstream 7.3-rc5 -- so the driver never binds and there's no
      # Tctl. Caelestia then falls back to the ACPI zone that sits at a
      # constant 20°C. Hand the ID to k10temp at runtime via new_id; drop
      # this once the kernel lists 0x114b itself.
      boot.kernelModules = [ "k10temp" ];
      services.udev.extraRules = ''
        ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x1022", ATTR{device}=="0x114b", RUN+="${pkgs.runtimeShell} -c '${pkgs.kmod}/bin/modprobe k10temp; echo 1022 114b > /sys/bus/pci/drivers/k10temp/new_id'"
      '';

      # AirPlay audio *out* (carried over from g14, now retired): z14 is the sender,
      # turning reachable AirPlay/Sonos receivers into PipeWire sinks. Needs
      # three things PipeWire doesn't do alone: avahi (module-raop-discover
      # browses mDNS via avahi's client lib; publish stays off, this only
      # browses), the raop-discover module (not in PipeWire's default set),
      # and firewall holes for the control/timing ports a receiver connects
      # back on (silent failure otherwise -- a Sonos answers up to SETUP and
      # never replies). AirPlay 1 (RAOP) only -- PipeWire has no
      # pair-setup/pair-verify for HomeKit pairing (an Apple TV 403s OPTIONS).
      # Receiving is the separate shairport-sync stack on 203-media
      # (modules/gigaplayer.nix).
      services.avahi = {
        enable = true;
        nssmdns4 = true;
        openFirewall = true; # UDP 5353 in, or the discovery replies are dropped
      };
      services.pipewire.raopOpenFirewall = true; # UDP 6001-6002: RAOP control + timing
      services.pipewire.extraConfig.pipewire."10-airplay" = {
        "context.modules" = [ { name = "libpipewire-module-raop-discover"; } ];
      };

      # The dock's screens, driven by hardcore_benz (plans/displaylink2.md;
      # module imported via lib/registry.nix). It replaces DisplayLinkManager,
      # which ran 110-150% CPU and heated the laptop. The service starts
      # when udev sees the dock and stops when it is unplugged.
      #
      # Rollback to DLM: drop this and set
      # `noughty.work.displaylink.enable = true` (modules/work/default.nix;
      # the requireFile installer is still in the store). Never both: they
      # claim the same USB interface.
      services.hardcore_benz.enable = true;

      # Development access, so a local build (~/git/hardcore_benz) can be
      # swapped in for the service without sudo: phonkd may stop and start
      # hardcore_benz.service, and gets the dock's USB node through logind
      # (`uaccess` must be tagged before 73-seat-late.rules applies it,
      # hence a 70- rules file rather than services.udev.extraRules, which
      # lands in 99-local.rules). The evdi cards survive the service
      # stopping and carry a logind ACL already, so a dev build reuses them.
      services.udev.packages = [
        (pkgs.writeTextFile {
          name = "hardcore-benz-dev-udev";
          destination = "/etc/udev/rules.d/70-hardcore-benz-dev.rules";
          text = ''
            SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="17e9", TAG+="uaccess"
          '';
        })
      ];
      security.polkit.extraConfig = ''
        polkit.addRule(function (action, subject) {
          if (action.id == "org.freedesktop.systemd1.manage-units" &&
              action.lookup("unit") == "hardcore_benz.service" &&
              subject.user == "phonkd") {
            return polkit.Result.YES;
          }
        });
      '';

      # See acpMixerPaths above. asDropin because both units come from
      # packages via systemd.packages -- a plain definition would replace the
      # packaged unit wholesale instead of adding one line to it.
      systemd.user.services.pipewire = {
        overrideStrategy = "asDropin";
        environment = aptxAdaptiveEnv // {
          ACP_PATHS_DIR = "${acpMixerPaths}";
        };
      };
      systemd.user.services.wireplumber = {
        overrideStrategy = "asDropin";
        # tuigreet needs no audio session. Its early BAP registration/removal
        # precedes the real user's endpoints and can leave MT7922 CIS creation
        # stuck at Command Disallowed until the adapter is power-cycled.
        unitConfig.ConditionUser = "!greeter";
        environment = aptxAdaptiveEnv // {
          ACP_PATHS_DIR = "${acpMixerPaths}";
        };
      };

      # Auto-brightness consumer (hardware.sensor.iio above only wakes the
      # ALS). wluma over clight/a hand-rolled timer per
      # plans/auto-brightness-z14.md: it learns a lux->brightness curve from
      # what you set by hand instead of shipping one, working with the
      # existing Super+I habit instead of against it.
      #
      # nixpkgs' wluma package builds only bin/wluma (postPatch drops
      # upstream's udev rule and unit), so both are recreated here:
      # 1. Config: this panel is amdgpu_bl1 / asus::kbd_backlight, not
      #    upstream's Dell defaults. /etc/xdg is first in XDG_CONFIG_DIRS so
      #    environment.etc suffices; the unit sets XDG_CONFIG_DIRS anyway
      #    since a systemd *user* unit doesn't inherit the login shell's env.
      # 2. A unit bound to hyprland-session.target (not
      #    graphical-session.target), same as everything under
      #    modules/hyprland.nix.
      #
      # Deliberately NOT added: upstream's udev rule + "video" group.
      # wluma's Backlight::new tries a direct sysfs write first and only
      # falls back to org.freedesktop.login1.Session.SetBrightness on
      # failure -- which it does here (file is root:root 0644) -- and that
      # D-Bus path (the same one brightnessctl/Super+I use) works because the
      # caller owns the active session, no group needed. Verified running as
      # phonkd (in dialout/wheel/networkmanager only, not video): logs show
      # it using D-Bus successfully.

      # Thresholds had to be measured: this sensor's scale=0.1/offset=0 means
      # a lit room at night reads raw=17 -> 1.7 lux -> cast to u64 1, so
      # upstream's ladder (which only breaks out "night" below 20 lux) would
      # leave this panel in the darkest bucket permanently. These thresholds
      # are that ladder compressed onto what the sensor actually produces;
      # confirmed classifying a lit room at night as "dark". To retune: read
      # in_illuminance_raw, divide by 10, adjust the nearest threshold --
      # getting one wrong only miscategorizes the bucket, wluma still learns
      # your preferred brightness inside it.
      #
      # Learned state lives outside Nix, in
      # ~/.local/share/wluma/<output-name>.yaml (eDP-1.yaml,
      # keyboard-asus.yaml) -- plain {lux, luma, brightness} YAML, survives
      # rebuilds; delete to make wluma forget and start over.
      #
      # Both outputs resolve enough steps to be worth listing: the panel
      # (max_brightness 399000) resolves 1% steps distinctly; the keyboard
      # (asus::kbd_backlight, max_brightness 3) only has 4 levels but that's
      # enough for the behaviour worth having (dark room on, daylight off).
      environment.etc."xdg/wluma/config.toml".text = ''
        [als.iio]
        path = "/sys/bus/iio/devices"
        thresholds = { 0 = "night", 1 = "dark", 3 = "dim", 10 = "normal", 30 = "bright", 100 = "outdoors" }

        [[output.backlight]]
        name = "eDP-1"
        path = "/sys/class/backlight/amdgpu_bl1"
        capturer = "none"

        [[keyboard]]
        name = "keyboard-asus"
        path = "/sys/class/leds/asus::kbd_backlight"
      '';

      # capturer = "none": screen-contents dimming (capturer = "wayland")
      # segfaults Hyprland 0.55.4 inside its own screencopy path
      # (CScreenshareFrame::copyDmabuf -> ... -> ~CHyprGLRenderbuffer
      # SIGSEGV) -- three crashes in ninety seconds took down the whole
      # session via Hyprland's watchdog safe-mode relaunch. Hyprland's bug,
      # not wluma's (wluma only requests frames through a protocol the
      # compositor advertises), but "none" sidesteps the path entirely
      # (feeds a constant luma, never touches Wayland) at the cost of
      # content-aware dimming. Worth retrying (set back to "wayland") on a
      # Hyprland bump.
      systemd.user.services.wluma = {
        description = "Adaptive brightness from ambient light";
        partOf = [ "hyprland-session.target" ];
        after = [ "hyprland-session.target" ];
        wantedBy = [ "hyprland-session.target" ];
        environment.XDG_CONFIG_DIRS = "/etc/xdg";
        serviceConfig = {
          ExecStart = lib.getExe pkgs.wluma;
          Restart = "always";
          RestartSec = 2;
        };
      };
    };
}
