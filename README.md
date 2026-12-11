# Orca for k3s

This image runs Orca’s full Linux package in headless mode with Codex, Claude Code, and Pi on `PATH`. The browser client and Orca Mobile share the same server, projects, and terminals. [Orca install docs](https://orca.dev/docs/install) · [Remote Orca Servers](https://orca.dev/docs/remote-servers)

## Image builds

[GitHub Actions](.github/workflows/image.yml) builds and tests `linux/amd64` and `linux/arm64`. It runs daily at 03:23 UTC and on pushes, pull requests, or manual dispatch. Successful default-branch runs publish `ghcr.io/jdamp/orca:latest` and a run-specific `build-<run-id>-<attempt>` tag using the repository’s `GITHUB_TOKEN`.

Each run resolves the current Orca release and the `latest` npm release of Codex, Claude Code, and Pi once for both architectures. Each image is built fresh and smoke-tested for agent startup, web assets, browser and mobile pairing links, and a WebSocket upgrade before publication.

## Deploy to k3s

1. In [deploy/orca.yaml](deploy/orca.yaml), replace `orca.example.com` in the ingress and in `ORCA_PAIRING_ADDRESS`. Keep the `wss://` scheme in the advertised address. Point that hostname at Traefik over a LAN or tailnet that both clients can reach.
2. Provide an `orca-tls` TLS secret with a certificate for that hostname in the deployment namespace. Both clients must trust its issuer. For an existing certificate and key, create the secret with the commands below. New GHCR packages default to private. For a private image, configure a registry secret in the same namespace using a GitHub personal access token (classic) with `read:packages` access and reference the secret in the pod’s `imagePullSecrets`. [GHCR authentication and visibility](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry)
3. Apply the manifest. The single replica uses a `local-path` PVC for `/home/node`, including Orca state, pairing credentials, agent sign-ins, and projects. This storage class keeps the data on one node. [K3s storage documentation](https://docs.k3s.io/add-ons/storage)

```sh
kubectl create namespace orca
kubectl -n orca create secret tls orca-tls --cert=fullchain.pem --key=privkey.pem
kubectl -n orca apply -f deploy/orca.yaml
kubectl -n orca rollout status deployment/orca
```

## Connect and sign in

For a browser, run the first command and open the HTTPS link printed under “Or open it in a browser”. For Orca Mobile, run the second command and scan the QR code or paste the link in the app’s **Pair** screen. Keep the links private because they grant access to this server.

```sh
kubectl -n orca exec deployment/orca -- sh -c 'orca-ide pair --address "$ORCA_PAIRING_ADDRESS"'
kubectl -n orca exec -it deployment/orca -- sh -c 'orca-ide pair --mobile --address "$ORCA_PAIRING_ADDRESS"'
```

Clone or create repositories under `/home/node/projects` and add them from the paired client, or register one from the pod with `orca-ide repo add --path /home/node/projects/<repo>`. Sign in from a terminal on the server using `codex login --device-auth`, `claude auth login`, or `pi` followed by `/login`. [Codex](https://github.com/openai/codex) · [Claude Code](https://code.claude.com/docs/en/setup) · [Pi](https://pi.dev/)

To roll out a fresh `latest` build, run `kubectl -n orca rollout restart deployment/orca`. For a repeatable deployment or rollback, set the image to a specific `build-<run-id>-<attempt>` tag or digest. Replacing the pod ends running agent and terminal processes. The PVC carries their saved data and the server identity across rollouts.

Orca’s embedded worktree browser and Codex’s Linux sandbox need a container runtime profile that permits unprivileged user namespaces. The Orca web client can connect with the supplied pod security settings.

## Try it locally

```sh
docker build --pull --no-cache -t orca:local .
sh scripts/smoke-test.sh orca:local
docker run -d --name orca -p 127.0.0.1:6768:6768 \
  -v orca-home:/home/node orca:local
docker exec orca orca-ide pair --address ws://localhost:6768
```

Open the printed localhost link on the Docker host. To build with specific versions, pass `ORCA_VERSION`, `CODEX_VERSION`, `CLAUDE_VERSION`, or `PI_VERSION` as a Docker build argument.
