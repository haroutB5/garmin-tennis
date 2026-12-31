# The real LineCall on an Android emulator: its balls near a line and their pictures over the simulator's ADB bridge.
# Before: `adb forward tcp:7381 tcp:7381`, and LineCall (tethered debug build) running: the bridge only connects to a phone app
# that is there. LineCall started again: touch <outdir>/connect. Ends after 25 min, or with touch <outdir>/stop.
# A ball's replay is opened once all its pictures are here; with touch <outdir>/atonce as soon as the ball itself is.
# Garmin's simulator (SDK 9.3.0) can lock up when a message lands while the app draws: its ADB thread and its VM thread then
# wait for each other's lock (seen on 31 Dec 2026, "stuck" in open.log). That is not the app: start it again.
W=$(xdotool search --onlyvisible --name "CIQ Simulator" | head -1)
log=/out/monkeydo.log
link() {
  for k in 1 2 3; do   # "ADB Disconnected."
    A=$(xdotool search --onlyvisible --name "^Alert$" 2>/dev/null | head -1); [ -n "$A" ] || break
    xdotool windowactivate --sync "$A" 2>/dev/null; xdotool key --window "$A" Return; sleep 0.7
  done
  xdotool windowactivate --sync "$W" 2>/dev/null; sleep 0.5
  xdotool mousemove 342 32 click 1; sleep 1; xdotool mousemove 330 57 click 1; sleep 1.5
  rm -f /out/connect
}
balls() { grep -c "PhoneLink near ball" $log 2>/dev/null || true; }
link
wtap 227 369 2     # START
wtap 227 340 1.5   # skip the coin toss
shot 00-score
seen=0; i=0; end=$(( $(date +%s) + 1500 ))
while [ "$(date +%s)" -lt "$end" ] && [ ! -f /out/stop ]; do
  [ -f /out/connect ] && link
  if [ "$(balls)" -gt "$seen" ]; then
    i=$((i + 1)); shot "$i-0-ball"
    if [ ! -f /out/atonce ]; then
      for k in $(seq 1 600); do tail -n 1 $log | grep -qE "pictures ([0-9]+) of \1 |pictures none" && break; sleep 0.1; done
    fi
    seen=$(balls); echo "$(date +%T) open $i: $(tail -n 1 $log)" >> /out/open.log
    shot "$i-1-button"
    wtap 262 227 0
    for k in $(seq -w 0 17); do sleep 0.75; shot "$i-2-$k"; done
    back_btn 0.8; shot "$i-3-back"
    cmp -s "/out/$i-3-back.png" "/out/$i-2-17.png" && { echo "$(date +%T) stuck after $i" >> /out/open.log; break; }
  fi
  sleep 0.1
done
