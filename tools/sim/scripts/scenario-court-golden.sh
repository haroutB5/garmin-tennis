# 0.3.0/0.3.1: pickers (selection boxes), coin toss (flip, HEADS/TAILS, who serves, re-toss), and the
# court in a best-of-3 golden-point match: me serving deuce/ad, them serving,
# a golden point (receiver picks) and a set tiebreak.
shot 01-setup
wtap 227 126 1.5             # Format row
wtap 227 375 1.5             # Tiebreak to 10
wtap 227 205 1.5             # Format row (the only row for TB10)
shot 02-format-picker-tb10
wtap 227 121 1.5             # Best of 3 sets
wtap 227 282 1.5             # Deuce rule row
wtap 227 249 1.5             # Golden point
wtap 227 282 1.5             # Deuce rule row again: Golden point selected
shot 03-deuce-picker-golden
back_btn 1.5
shot 04-setup-bo3-golden
wtap 227 369 2               # START -> who serves first?
shot 05-serve-picker
wtap 227 227 0.45            # COIN TOSS
shot 06-coin-mid-flip
sleep 1.15
shot 07-coin-landed
sleep 1.5                    # -> "Who serves?"
wtap 227 264 0.3             # RE-TOSS
shot 08-retoss-mid-flip
sleep 2.8
shot 09-retoss-who-serves
back_btn 1.2                 # back to the picker
shot 10-serve-picker-again
wtap 227 340 2               # bottom half: ME serves
shot 11-me-serve-deuce
me 1
shot 12-me-serve-ad
me 3                         # game me: 1-0, them to serve
shot 13-them-serve-deuce
opp 1
shot 14-them-serve-ad
opp 2; me 3                  # 40-40: golden point
shot 15-golden-point
opp 1                        # 1-1
for i in 1 2 3 4 5; do game_me; game_opp; done   # 6-6 -> tiebreak, I serve first
shot 16-set-tiebreak-0-0
opp 1
shot 17-set-tiebreak-0-1
me 2
shot 18-set-tiebreak-2-1
