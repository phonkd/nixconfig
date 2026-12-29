# aptX Adaptive codec plugin for PipeWire (theacrat/aptx-linux: a clean-room
# Rust encoder, MIT). Called from ./default.nix with the host's PipeWire; see
# plans/z14-aptx-adaptive.md.
#
# The build extracts the codec's numeric tables from Qualcomm's encoder
# library and refuses it unless every table matches upstream's checksums
# (spec/table-extraction.md). That library comes from the OnePlus 15 and is
# a build-time input only. It is never committed or published:
# blobs.home.phonkd.net is a tailnet-only Garage bucket (s3-garage.nix), so
# 205-builder fetches it by fixed hash.
{
  lib,
  rustPlatform,
  fetchFromForgejo,
  fetchurl,
  pkg-config,
  pipewire,
}:
let
  # PipeWire's private Bluetooth codec interface changed layout in 1.7.
  abi17 = lib.versions.majorMinor pipewire.version == "1.7";
  vendorEncoder = fetchurl {
    # OnePlus 15 CPH2747 16.0.2.401(EX01) dsp.img, adsp/; its sections match
    # upstream's known-good build identity (spec/table-extraction.md §1).
    url = "https://blobs.home.phonkd.net/aptx-adaptive/libaptXAdaptiveEnc.so";
    hash = "sha256-GsiBVxzR200lYRPURIMEAW3nP+3rwFmCSxsu0JWZ8Mk=";
  };
in
assert lib.assertMsg (abi17 || lib.versions.majorMinor pipewire.version == "1.6")
  "Check SPA_VERSION_BLUEZ5_CODEC_MEDIA and update the aptX Adaptive bindings for PipeWire ${pipewire.version}";
rustPlatform.buildRustPackage {
  pname = "spa-codec-aptx-adaptive";
  version = if abi17 then "0-unstable-2026-12-29" else "0-unstable-2026-10-15";

  # The original archive disappeared. The mirror's pipewire-abi17 branch
  # also marks the alternate HQ/LL mode as an endpoint companion.
  src = fetchFromForgejo {
    domain = "git.home.phonkd.net";
    owner = "phonkd";
    repo = "aptx-linux";
    rev =
      if abi17 then
        "324f9294a0a56e074b4afe2ca4258be02bd7e804"
      else
        "a30bbd8120f716312c082098a800e64a78e5fd87";
    hash =
      if abi17 then
        "sha256-mJxtUb+BeRHqJ6zRz1CqB8hTUueI8QkJf+jllU34O9w="
      else
        "sha256-HttlN/9TJgdz4tZYqqHMrx+WNFlhet5uLSuKY8/Emd4=";
  };

  cargoHash = "sha256-J281BMJ87PlnDZuDzSdYMfONPXNEBsQkdwtIAsmEH4M=";

  # pkg-config's libspa-0.2 plugindir is baked in as the fallback location
  # of the real aptX plugin, which this one loads and passes aptX, aptX HD
  # and aptX-LL through to (upstream ADR 0004). It must be the same PipeWire
  # build that loads this plugin.
  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ pipewire ];

  env.APTX_ADAPTIVE_SO = "${vendorEncoder}";

  cargoBuildFlags = [
    "-p"
    "spa-codec-aptx-adaptive"
  ];
  # The codec crate's reference-vector tests check the encoder, with the
  # extracted tables, bit for bit against upstream's packets.
  cargoTestFlags = [
    "-p"
    "aptx-adaptive"
  ]
  ++ lib.optionals abi17 [
    "-p"
    "spa-codec-aptx-adaptive"
  ];

  # Upstream's `aptx` slot: replace PipeWire's aptX codec plugin by putting
  # this directory first in SPA_PLUGIN_DIR.
  postInstall = ''
    install -Dm644 "$out/lib/libspa_codec_aptx_adaptive.so" \
      "$out/lib/spa-0.2/bluez5/libspa-codec-bluez5-aptx.so"
    rm "$out/lib/libspa_codec_aptx_adaptive.so"
  '';
}
