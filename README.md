# Local Dagster+ Nomad agent (smoke test)

Dev rig for the new `NomadUserCodeLauncher` against the **hooli / data-env-dev**
deployment, agent queue **testing-nomad**.

## Architecture

```
Mac host
├─ nomad agent -dev -bind=127.0.0.1   (native, via Homebrew)
│   - HTTP API on 127.0.0.1:4646
│   - uses /var/run/docker.sock to spawn sibling containers
│
└─ Docker Desktop
    ├─ dagster-plus-nomad-agent  (this dev image, network_mode=host)
    │     - reads NOMAD_ADDR=http://127.0.0.1:4646
    │     - reaches code-server containers via 127.0.0.1:<published_port>
    │
    └─ code-server-<location>  (spawned by Nomad with default bridge,
          dynamic gRPC port published to host)
```

Nomad runs **natively on the Mac**, not in Docker — HashiCorp does not
support running Nomad clients inside containers (cgroup conflicts).
The agent uses Docker Desktop's `network_mode: host` so it shares
Mac's localhost and can talk to a 127.0.0.1-bound Nomad without
exposing it to your LAN.

## Prerequisites

```sh
# 1. Install Nomad locally — use HashiCorp's tap, NOT plain `brew install nomad`
#    (which now resolves to a retired AD GUI app called "nomad-menu").
brew tap hashicorp/tap
brew install hashicorp/tap/nomad

# 2. Make sure your Mac user can talk to Docker Desktop's socket
#    (default Docker Desktop install gives the GUI user rw access).
ls -la /var/run/docker.sock
```

## Run

In one terminal — the Nomad agent on the Mac:

```sh
nomad agent -dev -bind=0.0.0.0 -log-level=INFO
```

No `sudo` needed on Mac dev mode — cgroup management is Linux-only and
Nomad on Mac just shells out to Docker Desktop's socket.

Verify it's up:

```sh
curl http://localhost:4646/v1/status/leader   # should print a quoted address
```

In another terminal — the Dagster+ agent:

```sh
cd ~/nomad-agent-dev
docker compose up --build
```

The agent container will:
1. Build (smoke-imports `NomadUserCodeLauncher` at the end of the Dockerfile).
2. Connect outbound to Dagster+.
3. Claim the `testing-nomad` queue.
4. Reconcile any code locations pinned to that queue (e.g. the
   `dagster-plus-nomad-test` repo) by registering Nomad jobs that talk
   to the Mac-host Nomad over `host.docker.internal:4646`.

## What success looks like

1. `curl http://localhost:4646/v1/jobs?meta=true` lists agent-managed
   code-server jobs once your project is deployed.
2. The Dagster+ Agents page shows a green agent with queue `testing-nomad`.
3. After pushing the project repo, the Locations page shows
   `dagster-plus-nomad-test` as Loaded.

## Tear down

```sh
docker compose down -v
docker network rm dagster-net 2>/dev/null
# Stop the native Nomad with Ctrl-C in its terminal.
```

## Caveats

This image overlays the new `dagster_nomad` + `dagster_cloud.workspace.nomad`
modules on top of a published `dagster-cloud` install. If the published
ABC has drifted, the build's `imports OK` smoke check will fail loudly.
Fix: pin `dagster-cloud` in `Dockerfile.agent`, or install the full
local checkout (more involved).
