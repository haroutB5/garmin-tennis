#!/usr/bin/env bash
set -euo pipefail

# Copy the built .prg onto a USB-connected Venu 3 (MTP via GVFS on Linux).
# Usage: ./sideload.sh [bin/rallytally-venu3.prg]

PRG="${1:-$(dirname "$0")/bin/rallytally-venu3.prg}"
[ -f "$PRG" ] || { echo "No $PRG: run ./build.sh first." >&2; exit 1; }

APPS_DIR=""
for cand in \
  "/run/user/$(id -u)/gvfs"/mtp:host=Garmin*/Primary/GARMIN/APPS \
  "/run/user/$(id -u)/gvfs"/mtp:host=*Garmin*/Internal*/GARMIN/APPS \
  "/run/user/$(id -u)/gvfs"/mtp:host=*/Primary/GARMIN/APPS \
  "/run/media/${USER}"/GARMIN/GARMIN/APPS \
  "/media/${USER}"/GARMIN/GARMIN/APPS; do
  if [ -d "$cand" ]; then
    APPS_DIR="$cand"
    break
  fi
done

if [ -z "$APPS_DIR" ]; then
  echo "Could not find the watch's GARMIN/APPS folder." >&2
  echo "Plug the Venu 3 in by USB, unlock it, open it once in the file manager (or: gio mount -li), then rerun." >&2
  echo "Manual copy: $PRG -> <watch>/GARMIN/APPS/RallyTally.prg" >&2
  exit 1
fi

cp "$PRG" "$APPS_DIR/RallyTally.prg"
echo "Copied $PRG -> $APPS_DIR/RallyTally.prg"
echo "Eject/unplug the watch. It shows 'Verifying Connect IQ'; then find Rally Tally under Apps (press START, scroll)."
