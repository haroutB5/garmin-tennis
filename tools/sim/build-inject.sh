#!/usr/bin/env bash
# Build bin/rallytally-inject-<dev>.prg: the app plus simulated LineCall calls.
# A second argument picks another injection: inject-auto (auto scoring, 0.6.0)
# builds bin/rallytally-inject-auto-<dev>.prg from tools/sim/inject-auto.jungle.
set -euo pipefail
cd "$(dirname "$0")/../.."
DEV=${1:-venu3}
J=${2:-inject}
MONKEYC="$(cat "$HOME/.Garmin/ConnectIQ/current-sdk.cfg")/bin/monkeyc"
KEY="${GARMIN_DEV_KEY:-$HOME/.config/garmin-ciq/developer_key.der}"
"$MONKEYC" -d "$DEV" -f "tools/sim/$J.jungle" -o "bin/rallytally-$J-$DEV.prg" -y "$KEY" -l 2 -w
