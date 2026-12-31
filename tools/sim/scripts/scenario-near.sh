# Balls near a line (0.8.0). Run with the inject-near build:
#   tools/sim/build-inject.sh venu3 inject-near && WAIT=10 tools/sim/run-sim.sh bin/rallytally-inject-near-venu3.prg venu3 tools/sim/out/near tools/sim/scripts/scenario-near.sh
# SimInjectNear.mc (times after the score screen's first tick, about 1.3 s after the server tap):
#   3 s   a ball near a line; 5 and 6 s the first pieces of its pictures; we open it with the button at 8 s
#   16 s+ the other pieces, while the still is on the screen: then the slow motion by itself
#   45 s+ fixed moments of every ball, one every 1.5 s, 13 s a ball; then the list
ms() { echo $(( $(date +%s%N) / 1000000 )); }
at() { local d=$(( T0 + $1 - $(ms) )); [ $d -gt 0 ] && sleep "$(awk "BEGIN{print $d/1000}")"; return 0; }
BALLS=${BALLS:-1}            # how many NearData.mc has
wtap 227 369 2               # START -> who serves first?
CLICK=$(ms)
wtap 227 340 0.1             # bottom half: ME serves first
T0=$(( CLICK + 1300 ))
at 2200;  shot 10-score-no-ball
at 4400;  shot 11-score-button-new
at 7300;  shot 12-score-button-still-here
at 8000;  wtap 215 227 0     # the button
at 8500;  shot 13-live-0.5s
at 9300;  shot 14-live-1.3s
at 10100; shot 15-live-2.1s
at 10900; shot 16-live-2.9s
at 12600; shot 17-live-still-first
at 15200; shot 18-live-still-lines
for k in 0 1 2 3 4 5 6 7; do at $(( 19000 + 1400 * k )); shot "2$k-live-rest-comes"; done
at 31000; wtap 60 227 0      # the left side: one picture back
at 31700; shot 30-one-back
wtap 60 227 0; sleep 0.6; shot 31-two-back
wtap 400 227 0; sleep 0.6; wtap 400 227 0; sleep 0.8; shot 32-back-at-the-touch
wtap 400 227 0; sleep 0.6; shot 33-one-on
start_btn 0.6;               shot 34-start-again
at 40000; back_btn 0.8;      shot 35-score-button-round
for b in $(seq 0 $(( BALLS - 1 ))); do
  for k in 0 1 2 3 4 5 6; do
    at $(( 45000 + 13000 * b + 2500 + 1500 * k + 900 )); shot "f$b$k-fixed"
  done
done
at $(( 45000 + 13000 * BALLS + 1300 )); shot 90-list
wtap 227 150 3; shot 91-from-the-list
back_btn 1.5; start_btn 2.5; shot 92-match-menu   # one BACK: from the list it opened over the score
wtap 227 260 1.5; shot 93-from-the-menu
