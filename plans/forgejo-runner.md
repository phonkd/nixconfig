# Forgejo Actions on 205-builder

**Repo:** nixconfig · **Status:** done

## Goal

Run one container job at a time for trusted repositories owned by `phonkd`.
Keep jobs off the Forgejo server and leave 205 available for Nix builds.

## Approach and rollout

- [x] Create a user-scoped runner in Forgejo. Keep its token in an encrypted
      per-app SOPS file and pass it to the runner as a systemd credential.
- [x] Enable Podman and `services.forgejo-runner` on 205 only. Use a Linux
      image with Bash, Git and Node for common actions. Disable privileged jobs,
      host execution and sharing the Podman socket with job containers.
- [x] Deploy with `deploy 205`. Verify the runner's scope, labels and heartbeat,
      and test a container's access to Forgejo over HTTPS.

## Using the runner

Set `runs-on: linux` or `runs-on: podman` in `.forgejo/workflows/*.yml`.
Both labels use `docker.io/library/node:24-bookworm`. The Actions cache is
disabled. On 2026-12-24 Forgejo showed `205-podman` online for `phonkd`.
A local `forgejo-runner exec` job on 205 verified Git, Node, HTTPS access to
Forgejo and the absence of both runtime sockets. There were no repositories
to test event dispatch.

## Risks and rollback

The runner service controls the system Podman socket. Only use trusted workflows;
move untrusted builds to a separate VM. Watch disk and CPU contention with Nix.
To retire it, revoke the runner in Forgejo, remove its configuration and encrypted
credential, then redeploy 205.
