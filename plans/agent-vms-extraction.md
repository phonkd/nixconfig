# Extract the agent VMs into their own flake

**Repo(s):** `nixconfig`, new private `phonkd/agent-vms`, live checkout on `204-agent`  
**Status:** in-progress

## Goal

Move `204-agent` and `205-builder` into a standalone GitHub repository that Hermes can change without write access to the whole homelab config. Hermes should commit locally, rebuild or deploy the affected VM, and push the verified commit.

## Approach

`agent-vms` depends one-way on `nixconfig` for shared modules and the encrypted shared secret file. It owns the two host modules and emits ordinary `nixosSystem` configurations plus deploy-rs nodes. `nixconfig` stops emitting those hosts but retains shared modules and the Hermes dashboard's reverse-proxy registration.

On `204-agent`, a scoped passwordless sudo rule permits `nixos-rebuild`; Hermes already has passwordless SSH/sudo access to `205-builder` through `phonkd`. A dedicated GitHub deploy key grants write access only to `agent-vms`. Repo-local `AGENTS.md` instructions define the commit → rebuild/deploy → push workflow.

## Steps

- [x] Create private `phonkd/agent-vms` and a standalone flake for both hosts.
- [x] Add host configuration, scoped rebuild permission, README, and Hermes workflow instructions.
- [x] Create a dedicated write deploy key and clone the repo on `204-agent`.
- [x] Remove the two host registry entries from `nixconfig` and update its operator guidance.
- [ ] Validate syntax, rebuild `204-agent`, deploy `205-builder`, verify services and SSH, then push.

## Open decisions

Defaulting to a private repo named `agent-vms`; the source contains only encrypted secrets, but there is no need to make this control plane public. Existing Hermes `nixconfig` checkouts stay in place for now.

## Risks / rollout

The first `204-agent` rebuild proves the new standalone module set and sudo path; a failed build leaves the running generation unchanged. `205-builder` deploys second through deploy-rs with magic rollback. Back out by deploying the previous generation and continuing to use the old `nixconfig` revision.
