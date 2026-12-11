# Add a Proxmox development VM

**Repo(s):** `nixconfig`, Proxmox host `oldblac`
**Status:** in-progress

## Goal

Create a new headless NixOS development VM named `206-dev`, reachable over SSH and the headscale tailnet, with the same server, build-offload, and observability baseline as the other homelab VMs.

## Approach

Clone Proxmox template 100 into a full VM on `nvme2`, preserving the partition UUIDs expected by `oldblac-vm`. Use VMID 206, 8 cores, 16 GB RAM, a 128 GB root disk, and VLAN 2. Add the host to the registry and a small host-specific module with LAN address `192.168.3.206/24`; use its assigned tailnet address for deploys. Bootstrap sops with the VM's SSH-derived age recipient rather than copying the shared private key onto the clone.

## Steps

- [x] Clone and configure VM 206, resize its root disk, and boot it.
- [x] Add `206-dev` to the registry and clan host list with a host-specific module.
- [ ] Parse the changed Nix files, commit to local `main`, and deploy only `206-dev`.
- [ ] Verify Proxmox configuration, LAN and tailnet connectivity, SSH, disk size, Tailscale SSH, and observability services.

## Open decisions

Defaulting to a headless general-purpose development server with 8 cores, 16 GB RAM, and 128 GB storage. These can be changed later with `qm set` / `qm resize`; no desktop or GPU passthrough is included.

## Risks / rollout

The change creates one new VM and does not alter existing hosts. Back out configuration with a Git revert; remove the Proxmox VM only if explicitly requested. Preserve unrelated working-tree changes in `flake.lock` and the untracked `result` path.
