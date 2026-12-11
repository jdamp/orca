#!/bin/sh
set -eu

image=${1:?Usage: sh scripts/smoke-test.sh IMAGE}
address=wss://orca.example.test
container=$(docker run --detach --cap-drop=ALL --security-opt=no-new-privileges \
    --shm-size=256m --publish 127.0.0.1::6768 \
    --env "ORCA_PAIRING_ADDRESS=$address" "$image")

cleanup() {
    status=$?
    if [ "$status" -ne 0 ]; then
        docker logs "$container" >&2 || true
    fi
    docker rm --force --volumes "$container" >/dev/null
}
trap cleanup EXIT

docker exec "$container" sh -ec 'test "$(id -u)" = 1000; codex --version; claude --version; pi --version'

http=$(docker port "$container" 6768/tcp)
for attempt in $(seq 1 45); do
    if page=$(curl --fail --silent --max-time 2 "http://$http/web-index.html"); then
        break
    fi
    if [ "$attempt" -eq 45 ]; then
        echo 'Orca did not serve its web client' >&2
        exit 1
    fi
    sleep 2
done
printf '%s\n' "$page" | grep -q '<script'

web_prefix="https://${address#wss://}/web-index.html#"
if ! docker exec "$container" orca-ide pair --address "$address" --json |
    jq -e --arg address "$address" --arg prefix "$web_prefix" '
        .result | .available and .scope == "runtime" and .endpoint == $address
        and (.webClientUrl | startswith($prefix))
    ' >/dev/null; then
    echo 'Orca did not generate a browser pairing link for the advertised address' >&2
    exit 1
fi
if ! docker exec "$container" orca-ide pair --mobile --address "$address" --json |
    jq -e --arg address "$address" '
        .result | .available and .scope == "mobile" and .endpoint == $address
        and (.pairingUrl | length > 0)
    ' >/dev/null; then
    echo 'Orca did not generate a mobile pairing link for the advertised address' >&2
    exit 1
fi

docker exec "$container" node -e '
    const socket = new WebSocket("ws://127.0.0.1:6768");
    const timeout = setTimeout(() => process.exit(1), 5000);
    socket.addEventListener("open", () => {
        clearTimeout(timeout);
        socket.close();
    });
    socket.addEventListener("error", () => process.exit(1));
'
