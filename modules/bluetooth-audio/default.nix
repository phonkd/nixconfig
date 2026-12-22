# Bluetooth audio for E (Bose, bluez_card.E4_58_BC_BE_26_6A) on the Linux
# desktops: LE Audio LC3 duplex (48 kHz music + microphone at once) and aptX
# Adaptive for playback-only listening. Built up on z14 -- see
# plans/z14-lc3-gaming-duplex.md, plans/z14-lc3-248kbps.md and
# plans/z14-aptx-adaptive.md. Controller-specific workarounds stay with their
# host (z14's MT7922 kernel SDU patch and greeter guard in modules/hosts/z14.nix).
#
# Options only; each host opts in. In builder.nix's alwaysImport.
{ inputs, ... }:
{
  flake.nixosModules.bluetooth-audio =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      cfg = config.noughty.bluetoothAudio;
      unstableAudio = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system};
      isZ14 = config.noughty.host.name == "z14";

      # Update the two master snapshots together. BlueZ announces late ISO
      # support after resume and PipeWire registers BAP when it appears.
      bluezMaster = unstableAudio.bluez.overrideAttrs (old: {
        version = "5.88-unstable-2026-12-29";
        src = unstableAudio.fetchFromGitHub {
          owner = "bluez";
          repo = "bluez";
          rev = "fc302ab6774cbf2ad20bd7a020bb0eff353863de";
          hash = "sha256-nEIf/ZxEcpE0HqwvF/n4vkxwHEQVyCqiFqItGnZVa6A=";
        };
        # Master has the UUID fix. Its tools link readline directly on Linux.
        patches = lib.filter (
          p:
          !(
            lib.hasSuffix "lreadline.patch" (toString p)
            || lib.hasSuffix "fix-uuid-discovery-segfault" (toString p)
          )
        ) old.patches;
        # BlueZ removed the deprecated gatttool; retain the other NixOS links.
        postInstall =
          lib.replaceStrings [ "install -Dm755 attrib/gatttool $out/bin/gatttool" ] [ "" ]
            old.postInstall;
      });

      pipewireMaster = unstableAudio.pipewire.overrideAttrs (old: {
        version = "1.7.0-unstable-2026-12-29";
        src = unstableAudio.fetchFromGitHub {
          owner = "PipeWire";
          repo = "pipewire";
          rev = "3181412573359289be7f18a160dc1e702095608a";
          hash = "sha256-F/uz7R/OWsp36k0ySTk7pWHv5wLLOTcwUzRDKz9IV2s=";
        };
        buildInputs = old.buildInputs ++ [ unstableAudio.libplist ]; # RAOP on 1.7
        # Nixpkgs enables Meson auto features. Preserve the 1.6 backend set.
        mesonFlags = old.mesonFlags ++ [
          (lib.mesonEnable "sndio" false)
          (lib.mesonEnable "bluez5-codec-lhdc" false)
          (lib.mesonEnable "bluez5-codec-ssc" false)
        ];
        # Keep Nix's JACK and installed-test paths; master has the compat fixes.
        patches = lib.filter (
          p:
          !(
            lib.hasSuffix "musl.patch" (toString p) || lib.hasSuffix "libcamera-0.8-compat.patch" (toString p)
          )
        ) old.patches;
      });
      # Keep E's LC3 gaming context and dual-bearer reconnect patch shared.
      # The settings setter changed in 1.7; check it before adopting a new series.
      pipewireBase = if isZ14 then pipewireMaster else unstableAudio.pipewire;
      settingsPatches = {
        "1.6" = ../../patches/pipewire-settings-1.6.patch;
        "1.7" = ../../patches/pipewire-settings-1.7.patch;
      };
      pipewireLeAudio = pipewireBase.overrideAttrs (old: {
        patches =
          old.patches
          ++ [
            ../../patches/pipewire-bap-context.patch
            settingsPatches.${lib.versions.majorMinor pipewireBase.version}
          ]
          ++ lib.optional isZ14 ../../patches/pipewire-1.7-z14.patch;
      });

      # Built against the PipeWire that loads it, whose aptX plugin it
      # replaces and passes aptX/aptX HD/aptX-LL through to. Unstable's Rust:
      # upstream needs >= 1.99.
      pipewire = config.services.pipewire.package;
      aptxAdaptive = unstableAudio.callPackage ./_aptx-adaptive.nix { inherit pipewire; };
      aptxAdaptiveEnv = {
        SPA_PLUGIN_DIR = "${aptxAdaptive}/lib/spa-0.2:${pipewire}/lib/spa-0.2";
        APTX_ADAPTIVE_SLOT = "aptx";
        APTX_ADAPTIVE_DEFAULT_MODE = "hq";
      };
    in
    {
      options.noughty.bluetoothAudio = {
        leAudio.enable = lib.mkEnableOption ''
          LE Audio LC3 duplex for E: BlueZ with its
          experimental interfaces and the kernel ISO socket, the patched
          PipeWire/WirePlumber, and E's tested 48_4_1 gaming-context preset.
          Needs a controller with CIS support (btmgmt info: cis-central)
        '';
        aptxAdaptive.enable = lib.mkEnableOption ''
          the aptX Adaptive codec plugin (theacrat/aptx-linux). Adds
          "A2DP Sink, codec aptX Adaptive" (HQ on connect, plus Low Latency)
          for any headset that advertises it. Supports PipeWire codec ABI 16 and 17
        '';
      };

      config = lib.mkMerge [
        (lib.mkIf cfg.leAudio.enable {
          # Enable BlueZ's experimental interfaces and only the kernel ISO
          # socket feature needed for BAP audio streams.
          hardware.bluetooth.settings.General = {
            Experimental = true;
            KernelExperimental = "6fbaf188-05e0-496a-9885-d6ddfdb4e03e";
          };
          hardware.bluetooth.package = if isZ14 then bluezMaster else unstableAudio.bluez;

          services.pipewire.package = pipewireLeAudio;
          # WirePlumber loads the Bluetooth SPA plugins from its linked PipeWire.
          services.pipewire.wireplumber.package =
            (unstableAudio.wireplumber.override { pipewire = pipewireLeAudio; }).overrideAttrs
              (old: {
                # Retain device rules before BlueZ negotiates on reconnect (0.5.18 regression).
                patches =
                  (old.patches or [ ])
                  ++ lib.optional (lib.versionOlder old.version "0.5.20")
                    ../../patches/wireplumber-bluez-store-before-activation.patch
                  ++ [ ../../patches/wireplumber-bluez-device-lifetime.patch ];
              });

          # E sounds robotic with the automatic 7.5 ms high-reliability preset.
          # 48_4_1 is listener-tested: 48 kHz stereo, 10 ms, 96 kbit/s per channel.
          # On z14 the plain a2dp-sink profile is aptX Adaptive HQ on E.
          services.pipewire.wireplumber.extraConfig."90-e-lc3" = {
            # WirePlumber treats bap-duplex as a headset profile. Restore the
            # playback profile four seconds after the last mic stream closes.
            "wireplumber.settings" = {
              "bluetooth.autoswitch-to-headset-profile" = isZ14;
            }
            // lib.optionalAttrs isZ14 {
              "bluetooth.autoswitch-restore-timeout" = 4000;
            };
            "device.profile.priority.rules" = lib.optional isZ14 {
              matches = [ { "device.name" = "bluez_card.E4_58_BC_BE_26_6A"; } ];
              actions.update-props.priorities = [ "a2dp-sink" ];
            };
            "monitor.bluez.rules" = [
              {
                matches = [ { "device.name" = "bluez_card.E4_58_BC_BE_26_6A"; } ];
                actions.update-props = {
                  # Connect both audio bearers so pavucontrol offers A2DP and
                  # LC3 duplex after reconnecting, without manual ConnectProfile calls.
                  "bluez5.auto-connect" = [
                    "a2dp_sink"
                    "bap_sink"
                    "bap_source"
                  ];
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
        })

        (lib.mkIf cfg.aptxAdaptive.enable {
          # asDropin: both units come from packages via systemd.packages, so a
          # plain definition would replace the packaged unit wholesale.
          systemd.user.services.pipewire = {
            overrideStrategy = "asDropin";
            environment = aptxAdaptiveEnv;
          };
          systemd.user.services.wireplumber = {
            overrideStrategy = "asDropin";
            environment = aptxAdaptiveEnv;
          };
        })
      ];
    };
}
