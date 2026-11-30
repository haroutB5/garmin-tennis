#!/usr/bin/env bash
# Runs INSIDE the ciq-sim container (see run-sim.sh). Env:
#   DEV     device id (venu3)
#   WAIT    seconds to wait after launching the app
#   MDARGS  extra monkeydo args (-t runs the unit tests)
#   SCRIPT  path of a shell snippet (in /work) driving the app; helpers below.
SDK=$(ls -d /home/harout/.Garmin/ConnectIQ/Sdks/connectiq-sdk-lin-9.3.0-*)
# The simulator segfaults when a device font (Roboto, Yantramanav for the number
# fonts, ...) is missing from ~/.Garmin/ConnectIQ/Fonts: copy the downloaded set.
mkdir -p $HOME/.Garmin/ConnectIQ/Fonts
cp /fonts/*.ttf $HOME/.Garmin/ConnectIQ/Fonts/ 2>/dev/null || cp $(find /usr/share/fonts -name Roboto-Regular.ttf | head -1) $HOME/.Garmin/ConnectIQ/Fonts/
export DISPLAY=:99 LIBGL_ALWAYS_SOFTWARE=1 GDK_BACKEND=x11 WEBKIT_DISABLE_COMPOSITING_MODE=1 NO_AT_BRIDGE=1
Xvfb :99 -screen 0 1280x1024x24 >/out/xvfb.log 2>&1 &
sleep 2
openbox >/out/openbox.log 2>&1 &
sleep 1
eval "$(dbus-launch --sh-syntax 2>/dev/null)"
$SDK/bin/simulator >/out/simulator.log 2>&1 &
SIM=$!
for i in $(seq 1 30); do ss -ltn | grep -q ':1234 ' && break; sleep 1; done
W=$(xdotool search --onlyvisible --name "CIQ Simulator" | head -1)
for i in 1 2 3 4 5; do [ -n "$W" ] && break; sleep 1; W=$(xdotool search --onlyvisible --name "CIQ Simulator" | head -1); done
xdotool windowmove $W 0 0

# Watch display origin on screen (window at 0,0 under openbox). Calibrated for venu3.
DX=${DX:-93}; DY=${DY:-251}; DS=${DS:-454}
# Device-image coordinates (simulator.json) -> screen: image origin = (DX-91, DY-206)
IX=$((DX - 91)); IY=$((DY - 206))
shot() { import -window root "/out/$1-full.png"; convert "/out/$1-full.png" -crop ${DS}x${DS}+${DX}+${DY} +repage "/out/$1.png"; }
wtap() { xdotool mousemove $((DX + $1)) $((DY + $2)) click 1; sleep "${3:-0.6}"; }
start_btn() { xdotool mousemove $((IX + 565)) $((IY + 289)) click 1; sleep "${1:-1.2}"; }
back_btn() { xdotool mousemove $((IX + 563)) $((IY + 573)) click 1; sleep "${1:-1.2}"; }
hold_back() { xdotool mousemove $((IX + 563)) $((IY + 573)) mousedown 1; sleep 2; xdotool mouseup 1; sleep 1.2; }
me() { for i in $(seq 1 "${1:-1}"); do wtap 227 340; done; }      # tap bottom half
opp() { for i in $(seq 1 "${1:-1}"); do wtap 227 110; done; }     # tap top half
game_me() { me 4; }
# Finger drag on the display from (x, y1) to (x, y2), in small steps like a real swipe.
drag() { xdotool mousemove $((DX + $1)) $((DY + $2)) mousedown 1; local n=12 i;
  for i in $(seq 1 $n); do xdotool mousemove $((DX + $1)) $((DY + $2 + ($3 - $2) * i / n)); sleep 0.015; done
  xdotool mouseup 1; sleep "${4:-1.5}"; }
game_opp() { opp 4; }

$SDK/bin/monkeydo /work/app.prg $DEV $MDARGS >/out/monkeydo.log 2>&1 &
MD=$!
sleep ${WAIT:-12}
shot 00-launch
[ -n "${SCRIPT:-}" ] && [ -f "$SCRIPT" ] && . "$SCRIPT"
if [ -n "$MDARGS" ]; then
  for i in $(seq 1 90); do grep -q "Ran [0-9]* tests" /out/monkeydo.log && break; sleep 1; done
fi
shot 99-final
kill $MD $SIM 2>/dev/null
# Hand the output back to the host user (the container runs as root).
[ -n "${HOST_UID:-}" ] && chown -R "$HOST_UID:${HOST_GID:-$HOST_UID}" /out
exit 0
