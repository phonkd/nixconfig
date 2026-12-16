# Distributed-build role modules (imported by name, not auto-applied).
#
#   builder-client -- offload x86_64-linux builds to 205-builder. Holds the
#                     nixremote PRIVATE key (via sops). oldblac-vm imports it,
#                     so every homelab VM is a build client (204-agent
#                     excepted: the tailnet ACL gives it no SSH).
#   builder-server -- accept offloaded builds: the nixremote account + its
#                     AUTHORIZED (public) key + trusted-users. Imported only
#                     by 205-builder.
#
# 205-builder inherits builder-client transitively via oldblac-vm, so it
# mkForce-disables the client wiring and imports builder-server instead.
{ ... }:
{
  flake.nixosModules.builder-client =
    { config, lib, ... }:
    {
      # nixremote PRIVATE key via sops-nix; server-sops supplies the default
      # sops file + age key. Add it under `nixremote_key:` in
      # modules/homelab/global-secrets/secret.yaml before deploying, or
      # activation fails on every oldblac VM.
      sops.secrets."nixremote_key" = { };

      nix.distributedBuilds = true;
      nix.settings.builders-use-substitutes = true;

      # Tailnet IP, not the LAN 192.168.3.205 this used to carry: homelab VMs
      # share a LAN with 205 so either worked for them, but z14 is a roaming
      # laptop and off-LAN the LAN IP is simply unreachable -- nix waits,
      # gives up, and builds the whole closure on the laptop instead. The Mac
      # already did it this way (modules/hosts/mac.nix).
      #
      # Port 22 here is Tailscale SSH (each host's real sshd is on :5432), so
      # the connection is authorised by tailnet identity + the headscale
      # ACL (tag:trusted, or tag:homelab as nixremote only); sshKey below is
      # belt-and-braces for if that path ever goes away.
      #
      # maxJobs is what actually caps how many builds this client runs on
      # 205 at once; 205's own max-jobs doesn't apply to offloaded builds.
      # It matches builder-server's max-jobs. The memory sizing is explained
      # there. Builds beyond the cap run locally if this host's max-jobs > 0.
      nix.buildMachines = [
        {
          hostName = "100.64.0.2";
          sshUser = "nixremote";
          sshKey = config.sops.secrets."nixremote_key".path;
          system = "x86_64-linux";
          maxJobs = 4;
          speedFactor = 2;
          supportedFeatures = [
            "nixos-test"
            "benchmark"
            "big-parallel"
            "kvm"
          ];
        }
        # Same box, aarch64-linux via qemu-user binfmt (registered in
        # 205-builder.nix) -- a build machine is only offered derivations
        # whose system it *declares*, so without this entry nothing reaches
        # 205's emulation ("platform mismatch"). Emulated, so it advertises
        # less than the native entry: no "kvm" (needs an aarch64 host CPU),
        # no "nixos-test" (qemu-user can't boot a VM), lower
        # speedFactor/maxJobs so it never out-ranks a real aarch64 machine.
        # Its slots draw on the same 15 GB as the native entry's; keeping
        # them half as many bounds a client's combined load on 205.
        {
          hostName = "100.64.0.2";
          sshUser = "nixremote";
          sshKey = config.sops.secrets."nixremote_key".path;
          system = "aarch64-linux";
          maxJobs = 2;
          speedFactor = 1;
          supportedFeatures = [ "big-parallel" ];
        }
      ];

      # Same key on both addresses: Tailscale SSH on :22 presents 205's
      # ed25519 host key, so the LAN pin stays valid for anyone ssh-ing over
      # 192.168.3.205 by hand.
      programs.ssh.knownHosts = {
        "100.64.0.2".publicKey =
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPRovQTSmDh+ooke5LdQK75qZeKvZCbcekwiaWK+WKeB";
        "192.168.3.205".publicKey =
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPRovQTSmDh+ooke5LdQK75qZeKvZCbcekwiaWK+WKeB";
      };
    };

  flake.nixosModules.builder-server =
    { ... }:
    {
      # Unprivileged account clients SSH in as; authorizes the PUBLIC half
      # of the nixremote keypair (private half lives in sops on the clients).
      users.users.nixremote = {
        isNormalUser = true;
        description = "Nix distributed-build account";
        openssh.authorizedKeys.keys = [
          "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDpYHN3c31izz5UxacR/23bT2YkZv34Wib4S71J66mVN nixremote@clients"
        ];
      };

      # A remote builder's SSH user must be trusted to push closures to the
      # local daemon (default trusted-users is just "root").
      nix.settings.trusted-users = [
        "root"
        "nixremote"
      ];

      # Sized to 205's 15 GB RAM, not its vCPU count (nix.gc is handled by
      # server-globalconfig). With cores = 0 a single C++ job ran 30
      # parallel compilers: quickshell 0.3.2 alone (Qt + precompiled
      # headers) held ~14.7 GB in 32 cc1plus processes, about 0.5 GB each
      # and up to 0.85 GB, and was OOM-killed over and over (2026-12-16).
      # Lowering max-jobs alone could not have fixed that, so `cores` is the
      # main lever. `max-jobs` multiplies it, so 4 jobs x 6 cores = 24
      # compilers, about 12 GB in the worst case. 205 went from 30 to 15
      # vCPUs with Proxmox's `cpu: host` (2026-12-16, for nested KVM), so
      # that cap oversubscribes the CPU; RAM is what OOM-killed builds, and
      # most derivations don't keep all their cores busy anyway. Most are
      # small and single-threaded, so they gain more from parallel jobs than
      # from cores; 4 jobs keeps them flowing.
      #
      # 205 applies `cores` to every build it runs, offloaded ones included.
      # `max-jobs` here only caps builds started on 205 itself: each daemon
      # connection schedules its own builds, so offloaded concurrency is the
      # clients' buildMachines maxJobs (builder-client above, mac.nix). Keep
      # them equal.
      nix.settings.cores = 6;
      nix.settings.max-jobs = 4;
      nix.optimise.automatic = true;

      # No swap at all before this (server-globalconfig: swapDevices = [ ]),
      # so any spike past RAM killed a compiler and failed its build; Nix
      # doesn't retry. The cap above covers the usual load. zram absorbs the
      # rare tail when several heavy builds or links coincide: compiler heaps
      # compress roughly 3:1, and CPU is the resource 205 has spare. Disk
      # swap would compete with the store on a 77%-full disk.
      #
      # systemd-oomd stays at the NixOS default (running, managing nothing).
      # oomd kills a whole cgroup, and nix-daemon.service holds the daemon
      # plus every client's in-flight builds. The kernel OOM killer picks
      # the single largest process, which costs less.
      zramSwap.enable = true;
    };
}
