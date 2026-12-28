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

      # E requires gaming context for working LE Audio duplex; the patch also
      # connects the missing audio bearer after Classic or LE reconnects. Shared
      # with WirePlumber's SPA loader below.
      pipewireLeAudio = unstableAudio.pipewire.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ../../patches/pipewire-bap-context.patch ];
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
          LE Audio LC3 duplex for E: BlueZ from nixpkgs-unstable with its
          experimental interfaces and the kernel ISO socket, the patched
          PipeWire/WirePlumber, and E's tested 48_4_1 gaming-context preset.
          Needs a controller with CIS support (btmgmt info: cis-central)
        '';
        aptxAdaptive.enable = lib.mkEnableOption ''
          the aptX Adaptive codec plugin (theacrat/aptx-linux). Adds
          "A2DP Sink, codec aptX Adaptive" (HQ on connect, plus Low Latency)
          for any headset that advertises it. Needs PipeWire 1.6.x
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
          # 5.87 includes BAP endpoint-configuration and ASE control-point
          # fixes, needed for E's LC3 microphone.
          hardware.bluetooth.package = unstableAudio.bluez;

          services.pipewire.package = pipewireLeAudio;
          # WirePlumber loads the Bluetooth SPA plugins from its linked PipeWire.
          services.pipewire.wireplumber.package =
            (unstableAudio.wireplumber.override { pipewire = pipewireLeAudio; }).overrideAttrs
              (old: {
                # Retain device rules before BlueZ negotiates on reconnect (0.5.18 regression).
                patches = (old.patches or [ ]) ++ [ ../../patches/wireplumber-bluez-device-lifetime.patch ];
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
