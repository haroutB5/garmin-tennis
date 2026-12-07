# LineCall auto scoring (0.6.0). Run with the inject-auto build:
#   tools/sim/build-inject.sh venu3 inject-auto && tools/sim/run-sim.sh bin/rallytally-inject-auto-venu3.prg venu3 tools/sim/out/auto tools/sim/scripts/scenario-autoscore.sh
# SimInjectAuto.mc: at 1 s "I'm at the camera end"; awards at 3, 10, 17, 25, 32,
# 39, 46, 53 and 60 s after the score screen's first tick (about 1.3 s after the
# server tap). Me serving, so the camera end serves. Expected score after each step in the names.
ms() { echo $(( $(date +%s%N) / 1000000 )); }
at() { local d=$(( T0 + $1 - $(ms) )); [ $d -gt 0 ] && sleep "$(awk "BEGIN{print $d/1000}")"; return 0; }
wtap 227 369 2               # START -> who serves first?
CLICK=$(ms)
wtap 227 340 0.1             # bottom half: ME serves first
T0=$(( CLICK + 1300 ))
at 2000;  shot 50-auto-0-0
at 3900;  shot 51-out-point-me-15-0
at 4500;  me 1               # I tap ME as well: nothing more
at 5100;  shot 52-tap-same-still-15-0
at 10900; shot 53-double-bounce-point-them-15-15
at 11500; back_btn 0.4       # BACK: undo the award
at 12500; shot 54-back-undone-15-0
at 17900; shot 55-out-point-them-15-15
at 18500; me 1               # I tap ME: the point moves to me
at 19200; shot 56-tap-other-moved-30-0
at 25900; shot 57-double-fault-point-them-30-15
at 32900; shot 58-ends-disagree-not-scored
at 39900; shot 59-double-bounce-check-end
at 44000; shot 60-footer-end-doubt
at 46900; shot 61-fault-ends-agree
at 50000; shot 62-footer-auto
at 53900; shot 63-duplicate-shown-not-scored-30-15
at 59300; me 1               # I score it myself first: 40-15
at 60900; shot 64-award-after-tap-already-scored-40-15
at 64000; shot 65-final-40-15
sleep 1
