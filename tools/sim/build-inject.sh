#!/usr/bin/env bash
# Build bin/rallytally-inject-<dev>.prg: the app plus simulated LineCall calls.
set -euo pipefail
cd "$(dirname "$0")/../.."
DEV=${1:-venu3}
MONKEYC="$(cat "$HOME/.Garmin/ConnectIQ/current-sdk.cfg")/bin/monkeyc"
KEY="${GARMIN_DEV_KEY:-$HOME/.config/garmin-ciq/developer_key.der}"
"$MONKEYC" -d "$DEV" -f tools/sim/inject.jungle -o "bin/rallytally-inject-$DEV.prg" -y "$KEY" -l 2 -w
