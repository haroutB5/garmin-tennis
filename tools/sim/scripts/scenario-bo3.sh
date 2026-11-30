# Best of 3, advantage: setup, pickers, server picker (I serve), set 1 6-4,
# set 2 with games/deuce/advantage, a set tiebreak, summary, Next match.
# Setup rows (Bo3): Format y=126, Deciding set y=204, Deuce rule y=282, START y=369.
shot 01-setup
wtap 227 126 1.5             # Format row
shot 02-format-picker
wtap 227 121 1.5             # Best of 3 sets
wtap 227 282 1.5             # Deuce rule row
shot 03-deuce-picker
wtap 227 163 1.5             # Advantage
wtap 227 369 2               # START -> who serves first?
shot 04-serve-picker
wtap 227 340 2               # bottom half: ME serves first
shot 05-start
for i in 1 2 3 4; do game_me; game_opp; done; game_me; game_me   # set 1: 6-4
game_me; game_opp; game_me   # set 2: 2-1
me 2; opp 1                  # 30-15
shot 06-set2-30-15
opp 1; me 1; opp 1           # 40-40
shot 07-deuce
me 1                         # AD me
shot 08-advantage
opp 3                        # deuce, AD them, game: 2-2
for i in 1 2 3 4; do game_me; game_opp; done   # 6-6 -> tiebreak
me 3; opp 2                  # tiebreak 3-2
shot 09-set-tiebreak-3-2
start_btn 1.5
shot 10-match-menu
back_btn 1.5
me 4                         # 7-2: set and match
sleep 1.5
shot 11-summary-bo3
wtap 132 312 2               # Next match button -> who serves first?
shot 12-serve-picker-next
wtap 227 110 2               # top half: THEM serve first
shot 13-match2-start
