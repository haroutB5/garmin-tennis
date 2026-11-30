# 0.3.1: coin toss lands on HEADS or TAILS, then "Who serves?" (top THEM,
# bottom ME, RE-TOSS in the middle). Several re-tosses so both faces show up
# (results are random), then tap ME. The THEM tap is in scenario-court-tb7.sh.
shot 01-setup
wtap 227 369 2               # START -> who serves first?
shot 02-serve-picker
wtap 227 227 0.45            # COIN TOSS
shot 03-coin-mid-flip
sleep 1.15
shot 04-coin-landed
sleep 1.5
shot 05-who-serves
for i in 1 2 3 4 5 6; do
  wtap 227 264 1.6           # RE-TOSS
  shot 06-retoss-$i-landed
  sleep 1.3
  shot 07-retoss-$i-who-serves
done
wtap 227 380 2               # bottom half: ME serves
shot 08-match-me-serves
