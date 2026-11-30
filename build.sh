#!/usr/bin/env bash
set -euo pipefail

# Build a signed Rally Tally .prg for one or more watches (default: venu3).
#   ./build.sh            -> bin/rallytally-venu3.prg
#   ./build.sh venu3 venu3s
# Signing key: $GARMIN_DEV_KEY or ~/.config/garmin-ciq/developer_key.der (never committed).
# Set TEST=1 to build the unit-test variant (bin/rallytally-test-<dev>.prg).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SDK_CFG="${HOME}/.Garmin/ConnectIQ/current-sdk.cfg"
KEY_PATH="${GARMIN_DEV_KEY:-${HOME}/.config/garmin-ciq/developer_key.der}"

[ -f "$SDK_CFG" ] || { echo "ERROR: Connect IQ SDK not configured ($SDK_CFG missing)." >&2; exit 1; }
MONKEYC="$(cat "$SDK_CFG")/bin/monkeyc"
[ -x "$MONKEYC" ] || { echo "ERROR: monkeyc not found at $MONKEYC" >&2; exit 1; }
[ -f "$KEY_PATH" ] || { echo "ERROR: developer signing key not found at $KEY_PATH" >&2; exit 1; }

# The version shown in the app must match the manifest.
MV="$(sed -nE 's/.*<iq:application [^>]*version="([0-9.]+)".*/\1/p' "$SCRIPT_DIR/manifest.xml")"
SV="$(sed -nE 's|.*<string id="AppVersion">([^<]*)</string>.*|\1|p' "$SCRIPT_DIR/resources/strings/strings.xml")"
[ "$MV" = "$SV" ] || { echo "ERROR: manifest version $MV != strings AppVersion $SV" >&2; exit 1; }
echo "App version: $MV"

DEVICES=("$@")
[ ${#DEVICES[@]} -eq 0 ] && DEVICES=("venu3")
mkdir -p "$SCRIPT_DIR/bin"

for DEV in "${DEVICES[@]}"; do
  EXTRA=()
  NAME="rallytally-${DEV}.prg"
  if [ "${TEST:-0}" = "1" ]; then
    EXTRA=(--unit-test)
    NAME="rallytally-test-${DEV}.prg"
  fi
  OUT="$SCRIPT_DIR/bin/$NAME"
  echo "Building for ${DEV} -> ${OUT}"
  "$MONKEYC" -d "$DEV" -f "$SCRIPT_DIR/monkey.jungle" -o "$OUT" -y "$KEY_PATH" -l 2 -w "${EXTRA[@]}"
  echo "Built: $OUT ($(stat -c%s "$OUT") bytes)"
done
