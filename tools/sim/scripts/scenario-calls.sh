# LineCall calls on the watch (0.5.0). Run with the inject build:
#   tools/sim/build-inject.sh && tools/sim/run-sim.sh bin/rallytally-inject-venu3.prg venu3 tools/sim/out/calls tools/sim/scripts/scenario-calls.sh
# SimInject.mc sends calls at 3, 10, 17, 24, 31, 38 and 45 s after the score
# screen's first tick (about 1.3 s after the server tap). Shots land inside each
# 2.5 s overlay; taps and BACK during an overlay must still score / undo.
ms() { echo $(( $(date +%s%N) / 1000000 )); }
at() { local d=$(( T0 + $1 - $(ms) )); [ $d -gt 0 ] && sleep "$(awk "BEGIN{print $d/1000}")"; return 0; }
shot 30-setup
wtap 227 369 2               # START -> who serves first?
CLICK=$(ms)
wtap 227 340 0.1             # bottom half: ME serves first
T0=$(( CLICK + 1300 ))
at 2000;  shot 31-score-0-0
at 3900;  shot 32-call-out
at 4300;  me 1               # tap ME while OUT shows: scores 15-0 and hides it
at 5000;  shot 33-after-tap-15-0
at 10900; shot 34-call-fault-1st-serve
at 17900; shot 35-call-close
at 21000; shot 36-close-gone
at 24900; shot 37-call-double-fault
at 25300; back_btn 0.4       # BACK while DOUBLE FAULT shows: undoes 15-0 and hides it
at 26000; shot 38-after-back-undone
at 31900; shot 39-call-in
at 38900; shot 40-call-test
at 46500; shot 41-stale-and-junk-ignored
sleep 1
