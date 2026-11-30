# 0.3.0: Tiebreak to 7 started from the coin toss START button, a few
# tiebreak points on the court, then the summary buttons.
wtap 227 126 1.5             # Format row
wtap 227 312 1.5             # Tiebreak to 7
shot 01-setup-tb7
wtap 227 369 2               # START -> who serves first?
wtap 227 227 2.2             # COIN TOSS, wait for it to land
shot 02-coin-landed
wtap 141 340 2               # START (left button)
shot 03-tb7-first-point
me 1; opp 1; me 1
shot 04-tb7-2-1
opp 1; me 1; opp 1
shot 05-tb7-3-3
opp 6                        # them to 9-3? (win by 2 at 7+): match over -> summary
sleep 1.5
shot 06-summary
