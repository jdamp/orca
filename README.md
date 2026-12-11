# Orca container image

This image runs Orca’s full Linux package in headless mode with Codex, Claude Code, and Pi on `PATH`. The browser client and Orca Mobile share the same server, projects, and terminals. [Orca install docs](https://orca.dev/docs/install) · [Remote Orca Servers](https://orca.dev/docs/remote-servers)

## Image builds

[GitHub Actions](.github/workflows/image.yml) builds and tests `linux/amd64` and `linux/arm64`. It runs daily at 03:23 UTC and on pushes, pull requests, or manual dispatch. Successful default-branch runs publish `ghcr.io/jdamp/orca:latest` and a run-specific `build-<run-id>-<attempt>` tag using the repository’s `GITHUB_TOKEN`.

Each run resolves the current Orca release and the `latest` npm release of Codex, Claude Code, and Pi once for both architectures. Each image is built fresh and smoke-tested for agent startup, web assets, browser and mobile pairing links, and a WebSocket upgrade before publication.

The k3s manifests and cluster setup instructions live in the [homelab repository](https://github.com/jdamp/homelab/tree/main/kubernetes/apps/orca).

## Try it locally

```sh
docker build --pull --no-cache -t orca:local .
sh scripts/smoke-test.sh orca:local
docker run -d --name orca -p 127.0.0.1:6768:6768 \
  -v orca-home:/home/node orca:local
docker exec orca orca-ide pair --address ws://localhost:6768
```

Open the printed localhost link on the Docker host. To build with specific versions, pass `ORCA_VERSION`, `CODEX_VERSION`, `CLAUDE_VERSION`, or `PI_VERSION` as a Docker build argument.
