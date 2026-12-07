#!/usr/bin/env bash
# Run a .prg in the Connect IQ simulator inside Docker (Xvfb), headless.
# Usage: tools/sim/run-sim.sh <prg> <device> <outdir> [script.sh]
#   env WAIT=secs after launch (default 12); MDARGS=-t for unit tests.
# Only the SDK and device profiles are mounted (not ~/.Garmin: token.json lives there).
set -euo pipefail
PRG=$(readlink -f "$1"); DEV=$2; mkdir -p "$3"; OUT=$(readlink -f "$3"); SCR=${4:-}
HERE=$(dirname "$(readlink -f "$0")")
G=/home/harout/.Garmin/ConnectIQ
ARGS=(-v $G/Sdks:$G/Sdks:ro -v $G/Devices:$G/Devices:ro
      -v $G/Fonts:/fonts:ro   # device fonts: connect-iq-sdk-manager device download -d venu3 --include-fonts
      -v "$HERE/in-container.sh:/in-container.sh:ro" -v "$PRG:/work/app.prg:ro" -v "$OUT:/out"
      -e HOME=/home/harout -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" -e DEV="$DEV" -e WAIT="${WAIT:-12}" -e MDARGS="${MDARGS:-}")
if [ -n "$SCR" ]; then ARGS+=(-v "$(readlink -f "$SCR"):/work/script.sh:ro" -e SCRIPT=/work/script.sh); fi
[ -n "${DX:-}" ] && ARGS+=(-e DX="$DX" -e DY="$DY")
# NET=host: share the host's network, so the simulator's ADB bridge reaches an
# `adb forward tcp:7381 tcp:7381` to an Android emulator running LineCall (debug, tethered).
[ -n "${NET:-}" ] && ARGS+=(--network "$NET")
docker image inspect ciq-sim:ubuntu2204 >/dev/null 2>&1 || docker build -t ciq-sim:ubuntu2204 "$HERE"
exec bash /home/harout/Claude/AI/dev-team/tools/heavy-job.sh --label ciq-sim -- \
  docker run --rm --name "ciq-sim-$$" "${ARGS[@]}" ciq-sim:ubuntu2204 bash /in-container.sh
