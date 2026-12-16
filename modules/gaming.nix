{ inputs, self, ... }:

{
  flake.homeModules.gaming =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    {
      programs.prismlauncher.enable = false;
      home.packages = with pkgs; [
        (prismlauncher.override {
          additionalPrograms = [ ffmpeg ];

          jdks = [
            graalvmPackages.graalvm-ce
            # GTK off: on Linux zulu8 links gtk2, marked broken in nixos-26.11.
            # Minecraft renders through LWJGL, so only Swing's native look is lost.
            (zulu8.override { gtkSupport = false; })
            zulu17
            zulu
          ];
        })
      ];
    };
}
