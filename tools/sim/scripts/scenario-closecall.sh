# Close call replays (0.7.0). Run with the inject-cc build:
#   tools/sim/build-inject.sh venu3 inject-cc && WAIT=10 tools/sim/run-sim.sh bin/rallytally-inject-cc-venu3.prg venu3 tools/sim/out/closecall tools/sim/scripts/scenario-closecall.sh
# SimInjectCC.mc (times after the score screen's first tick, about 1.3 s after the server tap):
#   3 s   FAULT call + its record: the red call, then the prompt; we tap REPLAY and it plays live
#   16 s  a close IN by itself: the prompt; a tap elsewhere hides it and does not score
#   20 s  too close to call (far): the prompt; START plays it
#   30 s+ frozen moments of every verdict, near and far (one every 2 s)
#   60 s  the Recent close calls list; we open the second one
ms() { echo $(( $(date +%s%N) / 1000000 )); }
at() { local d=$(( T0 + $1 - $(ms) )); [ $d -gt 0 ] && sleep "$(awk "BEGIN{print $d/1000}")"; return 0; }
wtap 227 369 2               # START -> who serves first?
CLICK=$(ms)
wtap 227 340 0.1             # bottom half: ME serves first
T0=$(( CLICK + 1300 ))
at 2000;  shot 70-score-0-0
at 3800;  shot 71-call-fault-first
at 6400;  shot 72-prompt-out-near-service-line
at 7000;  wtap 227 331 0     # REPLAY
R=$(ms)
at 7400;  shot 73-live-0.4s-overview
at 9400;  shot 74-live-2.4s-above-the-mark
at 11300; shot 75-live-4.3s-verdict-at-ground
at 13300; shot 76-live-end-from-above
at 14000; back_btn 0.6       # BACK: the replay closes
at 15000; shot 77-score-after-replay-0-0
at 16900; shot 78-prompt-in-near-alone
at 17500; wtap 227 110 0     # a tap on THEM's half: hides the prompt, scores nothing
at 18300; shot 79-prompt-hidden-still-0-0
at 20900; shot 80-prompt-too-close-far
at 21500; start_btn 0        # START plays it
at 23500; shot 81-live-close-far-2.0s
at 27300; shot 82-live-close-far-end
for k in $(seq 0 14); do
  at $(( 31000 + 2000 * k )); shot $(printf "9%02d-frozen" $k)
done
at 61200; shot 85-recent-close-calls
wtap 227 300 2.5             # the second row: plays it
shot 86-replay-from-list-2s
sleep 4
shot 87-replay-from-list-end
back_btn 1.0                 # -> score (from the list it opened over the score)
start_btn 1.5                # the match menu: "Close calls"
shot 88-match-menu
drag 227 330 120 1.5
shot 89-match-menu-close-calls
sleep 1
