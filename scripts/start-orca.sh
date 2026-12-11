#!/bin/sh
set -eu

if [ "$#" -gt 0 ]; then
    exec "$@"
fi

mkdir -p "$HOME/projects"
exec orca-ide serve --no-pairing --bind 0.0.0.0 --port 6768 \
    --pairing-address "${ORCA_PAIRING_ADDRESS:-ws://localhost:6768}"
