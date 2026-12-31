# Play goes on while a replay is open (0.8.0). Run with the inject-over build:
#   tools/sim/build-inject.sh venu3 inject-over && WAIT=10 tools/sim/run-sim.sh bin/rallytally-inject-over-venu3.prg venu3 tools/sim/out/over tools/sim/scripts/scenario-over.sh
# SimInjectOver.mc (times after the score screen's first tick, about 1.3 s after the server tap). Its "OVER" lines in the
# log say the points and what is open after each step.
#   3 s   a ball near a line and its pictures; we open it with the button at 8 s
#   9.5 s a call with a point over the replay: it goes away by itself, and the replay goes on where it was
#   14 s  a call: a tap hides it, and does nothing else
#   18 s  a point: BACK hides it, and the replay stays
#   40 s  nobody touched the replay for 20 s: a point closes it and shows over the score; BACK then takes the point back
#   46 s  the list: a ball opened from it closes the same way, to the score and not to the list
#   74 s  a close call's replay, and a call over that
ms() { echo $(( $(date +%s%N) / 1000000 )); }
at() { local d=$(( T0 + $1 - $(ms) )); [ $d -gt 0 ] && sleep "$(awk "BEGIN{print $d/1000}")"; return 0; }
wtap 227 369 2               # START -> who serves first?
CLICK=$(ms)
wtap 227 340 0.1             # bottom half: ME serves first
T0=$(( CLICK + 1300 ))
at 8000;  wtap 215 227 0     # the button
at 9200;  shot 10-replay-before-the-call
at 10300; shot 11-call-and-point-over-it
at 13200; shot 12-replay-goes-on
at 14800; shot 13-call-over-it
wtap 60 227 0.6;             shot 14-hidden-by-a-tap
at 18900; shot 15-point-over-it
back_btn 0.7;                shot 16-hidden-by-back
at 39000; shot 17-replay-still-open
at 42000; shot 18-point-closed-it
at 44000; back_btn 0.8;      shot 19-back-takes-it-back
at 47000; shot 20-list
wtap 227 150 1;              shot 21-from-the-list
at 71000; shot 22-point-closed-it
at 73500; shot 23-score
at 75500; shot 24-close-call-replay
at 77000; shot 25-call-over-it
at 79500; shot 26-close-call-replay-goes-on
back_btn 1;                  shot 27-score
sleep 1.5
