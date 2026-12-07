# End-to-end check with the real LineCall app (no injected calls).
# The normal build listens for phone messages; LineCall runs on an Android
# emulator as a debug build made with -PwatchTethered=true.
#   adb forward tcp:7381 tcp:7381          # host -> emulator, where LineCall's SDK listens
#   NET=host WAIT=10 tools/sim/run-sim.sh bin/rallytally-venu3.prg venu3 tools/sim/out/bridge tools/sim/scripts/bridge-linecall.sh
# Then press "Send test call" in LineCall (Settings > Garmin watch), or in a debug
# build open the deep link linecall-debug://watch-test (agent-device open
# com.haroutb5.linecall linecall-debug://watch-test). Each call
# the watch logs gets two shots (just after it arrives and 1.5 s later).
# Ends after BRIDGE_S seconds (default 600) or when /out/stop exists.
W=$(xdotool search --onlyvisible --name "CIQ Simulator" | head -1)
xdotool windowactivate --sync "$W" 2>/dev/null; sleep 0.5
# Menu "adb Connection" > Start (its Ctrl+F1 shortcut does not fire under Xvfb).
xdotool mousemove 342 32 click 1; sleep 1
xdotool mousemove 330 57 click 1; sleep 2
shot 50-bridge-started
wtap 227 369 2                         # START -> who serves first?
wtap 227 340 1.5                       # ME serves first: score screen
shot 51-score-waiting
seen=0; i=0; end=$(( $(date +%s) + ${BRIDGE_S:-600} ))
while [ "$(date +%s)" -lt "$end" ] && [ ! -f /out/stop ]; do
  n=$(grep -c "PhoneLink call" /out/monkeydo.log 2>/dev/null || true)
  if [ "${n:-0}" -gt "$seen" ]; then
    seen=$n; i=$((i + 1))
    shot "$(printf '6%d-call-%d' "$i" "$i")"
    sleep 1.5; shot "$(printf '6%d-call-%d-later' "$i" "$i")"
  fi
  sleep 0.1
done
shot 59-bridge-end
