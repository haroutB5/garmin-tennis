# Best of 3, advantage, I serve first: format menu, a normal game, deuce, a set tiebreak.
shot 01-setup
wtap 227 255 1.5             # Format row
shot 02-format-menu
back_btn 1.5
wtap 227 150 2               # Start match
game_me; game_opp; game_me   # 2-1
me 2; opp 1                  # 30-15 in game 4
shot 03-game-30-15
opp 1; me 1; opp 1           # 40-40
shot 04-deuce
me 1                         # AD me
shot 05-advantage
opp 3                        # deuce, AD them, game: 2-2
for i in 1 2 3 4; do game_me; game_opp; done   # 6-6 -> tiebreak
shot 06-tiebreak-start
me 3; opp 2                  # tiebreak 3-2
shot 07-set-tiebreak-3-2
opp 1                        # 3-3: 6 points -> change ends
shot 08-tiebreak-change-ends
me 4                         # 7-3: set 1 to me 7-6(3)
shot 09-set2-start
start_btn 1.5
shot 10-match-menu
back_btn 1.5
