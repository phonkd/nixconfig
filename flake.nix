{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    # Newer-than-stable packages, picked per use (tailscale, traefik, jellyfin,
    # immich, ...). Not moved by the stable channel bump.
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";

    # Update Forgejo security releases independently of Traefik and Tailscale.
    nixpkgs-forgejo.url = "github:nixos/nixpkgs/nixos-unstable";
    # REA (Reverse Engineer Anything) as a pinned Nix package, wrapped with
    # Ghidra/JDK from its own nixpkgs. Deliberately NOT following our nixpkgs:
    # rea-agents only accepts Ghidra 12.1.x, and its lock keeps it there.
    rea-flake.url = "github:Fractal-Tess/rea-flake";
    rea-icaclient.url = "git+https://git.home.phonkd.net/phonkd/rea-icaclient.git";
    playah.url = "git+https://git.home.phonkd.net/phonkd/playah.git";
    soundport.url = "git+ssh://git@git.home.phonkd.net:2222/phonkd/soundport.git";
    nixpkgs-fork.url = "github:phonkd/nixpkgs/master";
    # Headscale 0.29.8 fixes per-peer capability reporting for Tailscale 1.106,
    # scoped to observability; older versions break handshakes with 1.104 peers.
    nixpkgs-headscale.url = "github:nixos/nixpkgs/f13cc2263db2091fb4650f8029eb334455cbde33";
    # Retain the pre-migration Immich 3.0.2 package source for paired-state
    # recovery; the service now selects unstable. See plans/immich-upgrade-2026-10-28.md.
    nixpkgs-immich.url = "github:nixos/nixpkgs/e7a3ca8092b61ff85b6a45bf863ea2b2d6a661b3";
    # nix-on-droid (modules/hosts/android.nix). PINNED as a pair, load-bearing
    # -- current nixpkgs/home-manager don't work on Android. Verified working
    # on the phone in April 2026 (nixpkgs-unstable 2026-01-21); must be the
    # *full* 40-char hash (a 39-char rev isn't a valid github ref and won't
    # lock). home-manager is pinned to the same era. Don't move either alone:
    # a newer home-manager reads `${pkgs.path}/lib/services/lib.nix`, which
    # this nixpkgs predates (eval dies: "path .../lib/services/lib.nix does
    # not exist"); an older one (release-25.11) lacks
    # `programs.fzf.enableNushellIntegration`.
    nixpkgs-android.url = "github:nixos/nixpkgs/88d3861acdd3d2f0e361767018218e51810df8a1";
    home-manager-android.url = "github:nix-community/home-manager/0adb9993274f27168ec0d6c13ec292f03dc328d0";

    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";

    wrapper-modules.url = "github:BirdeeHub/nix-wrapper-modules";
    wrapper-modules.inputs.nixpkgs.follows = "nixpkgs";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Release branch matching nixpkgs: master tracks unstable and asserts
    # package versions stable doesn't have yet.
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    hyprland.url = "git+https://github.com/hyprwm/Hyprland?submodules=1";
    monique = {
      url = "github:ToRvaLDz/monique";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    screenening = {
      url = "github:phonkd/screenening";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.monique.follows = "monique";
    };
    # Makes nix-installed .app bundles launchable on the Mac: home-manager's
    # `targets.darwin.linkApps` symlinks bundles into ~/Applications/Home
    # Manager Apps, but that target lives on the /nix volume (mounted
    # `nobrowse`, invisible to Spotlight/Finder) -- apps install but are never
    # indexed, unreachable on Tahoe's Spotlight-driven Applications view.
    # mac-app-util's "trampoline" (a real, indexed .app on the boot volume
    # that launches the store one) is upstream's only working fix; copying,
    # symlinking and macOS aliases all fail.
    #
    # Follows our nixpkgs, NOT its own pin: that gives sbcl 2.6.4, and
    # sbcl < 2.6.6 can't start under macOS 27 -- its ~52 GB "GPU Carveout"
    # region (past the dyld shared cache, up to 0xfc0000000) overlaps sbcl's
    # fixed low spaces, so its first MAP_FIXED hits EACCES ("failed to
    # allocate 1048576 bytes at 0x300100000"). That aborts `mac-app-util
    # sync-trampolines` and the whole home-manager activation. nixos-26.11
    # ships sbcl 2.6.9 (2.6.6 moved the addresses).
    mac-app-util = {
      url = "github:hraban/mac-app-util";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Caelestia -- the Quickshell desktop shell for the Hyprland session
    # (modules/hyprland.nix), sole consumer. Deliberately NOT following our
    # nixpkgs: it builds quickshell from its own pin, costing a handful of
    # derivations (quickshell, cpptrace, m3shapes, three caelestia C++ bits)
    # with the other ~650 paths, Qt6 included, substituting from
    # cache.nixos.org. Following our nixpkgs would rebuild all of that
    # against an untested Qt6 -- a second nixpkgs and Qt6 in the closure is
    # the honest cost of borrowing someone else's shell. Build offloads to
    # 205-builder like everything else.
    # Track the latest tested upstream release; the package's own Nix version
    # remains hardcoded to 1.0.0 even for the 2.x releases. 2.6.0 needs
    # Hyprland >= 0.57 (upstream #2260), which nixos-26.11 ships.
    caelestia.url = "github:caelestia-dots/shell/v2.6.0";
    # git.outfoxxed.me prompts for credentials. Match Caelestia's Quickshell
    # revision on the public mirror when updating the shell.
    caelestia.inputs.quickshell.url = "github:quickshell-mirror/quickshell/9b0f339b19057f4731bf3b48293307d7ef241671";
    caelestia.inputs.quickshell.inputs.nixpkgs.follows = "caelestia/nixpkgs";
    # Prebuilt Vicinae extension packages; the application itself comes from
    # nixpkgs and uses Home Manager's native programs.vicinae module.
    vicinae-extensions = {
      url = "github:vicinaehq/extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix.url = "github:Mic92/sops-nix";
    # clan-core builds the hosts listed in modules/builder.nix's `clanHosts`
    # (plans/clan-lol-migration.md). Still on clan's 26.05 branch on purpose:
    # clan has no 26.11 branch yet and `main` tracks unstable, so this runs
    # the 26.05 clan code on our 26.11 nixpkgs via the follows below
    # (plans/nixos-26.11.md). Move the URL to 26.11 once it exists. Release
    # branches live on git.clan.lol only -- the GitHub mirror has none.
    # sops-nix.follows is mandatory: clanCore imports sops-nix itself, and two
    # sops-nix store paths abort eval with "option sops.* already declared".
    clan-core = {
      url = "https://git.clan.lol/clan/clan-core/archive/26.05.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.sops-nix.follows = "sops-nix";
      inputs.nix-darwin.follows = "nix-darwin";
    };
    # deploy-rs: `deploy <host>` builds (offloaded to 205 via nix.buildMachines)
    # and activates a NixOS host with magic rollback. Nodes are generated from
    # lib/registry.nix in modules/deploy.nix.
    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-on-droid = {
      url = "github:nix-community/nix-on-droid/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-flatpak.url = "github:gmodena/nix-flatpak/v0.7.0";
    betterbird-theme = {
      url = "git+ssh://git@github.com/phonkd/betterbird-theme.git";
      flake = false;
    };
    kubectl-aliases = {
      url = "github:phonkd/kubectl-aliases";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Zen Browser (Firefox fork). Follows our nixpkgs so the desktops get
    # native GPU acceleration -- nixGL is only needed off NixOS.
    zen-browser = {
      url = "github:youwen5/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    try-rs = {
      url = "github:phonkd/try-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    apkmirror = {
      url = "path:/home/phonkd/work/tries/apkmirror";
      flake = false;
    };
    wutchatwusdat = {
      url = "github:phonkd/wutchatwusdat";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Reproducible baseline. The desktop module follows newer Forgejo releases.
    underplay = {
      url = "git+https://git.home.phonkd.net/phonkd/underplay.git?ref=refs/tags/v0.3.24";
      flake = false;
    };
    # z14's dock video driver (plans/displaylink2.md). Its module builds
    # the daemon against the host's own boot.kernelPackages.evdi, so
    # following our nixpkgs only saves fetching a second one.
    hardcore_benz = {
      url = "git+https://git.home.phonkd.net/phonkd/hardcore_benz.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Daily-updated AI agent packages for NixOS desktops. Keep upstream's
    # nixpkgs pin so its prebuilt packages use the Numtide cache.
    llm-agents.url = "github:numtide/llm-agents.nix";
    # Official Kimi Code CLI. Keep its nixpkgs pin: the native build requires
    # Node.js 24.15 or newer and upstream checks that requirement at eval time.
    kimi-code.url = "github:MoonshotAI/kimi-code";
    nixflix = {
      url = "github:kiriwalawren/nixflix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    simple-nixos-mailserver = {
      url = "gitlab:simple-nixos-mailserver/nixos-mailserver/nixos-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Hermes Agent (Nous Research). Intentionally NOT following our nixpkgs:
    # the package is built with uv2nix against the upstream-pinned
    # nixos-unstable, and forcing it onto our stable nixpkgs can break the venv.
    hermes-agent.url = "github:NousResearch/hermes-agent";
    # slop-trove: personal-data embedding/search platform (own repo, "the thing").
    # TEMPORARILY on discord-dce-ingest for the DiscordChatExporter ingester
    # 204's sources.discord now needs. Flip back to the bare URL once
    # phonkd/slop-trove#2 merges -- nothing else here wants the branch.
    slop-trove = {
      url = "github:phonkd/slop-trove/discord-dce-ingest";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-parts,
      import-tree,
      wrapper-modules,
      kubectl-aliases,
      nixflix,
      ...
    }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        wrapper-modules.flakeModules.default
        inputs.clan-core.flakeModules.default
        (import-tree ./modules)
      ];
    };
}
