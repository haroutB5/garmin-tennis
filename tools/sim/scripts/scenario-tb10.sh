# Tiebreak to 10: pick the format, coin toss for the server, play to 9-9,
# then 11-9; summary; Save.
wtap 227 126 1.5             # Format row
wtap 227 373 1.5             # Tiebreak to 10 (5th row)
shot 01-setup-tb10
wtap 227 369 2               # START
wtap 227 227 2.2             # Coin toss (lands after ~1.3 s)
shot 02-coin-landed
wtap 141 340 0.6             # START with the tossed server
shot 03-coin-toss-toast
for i in $(seq 1 9); do me 1; opp 1; done
sleep 2
shot 04-tb10-9-9
me 1
shot 05-tb10-10-9
me 1                         # 11-9: match over -> summary
sleep 1.5
shot 06-summary-tb10
start_btn 1.5
shot 07-finish-menu
back_btn 1.5
wtap 227 374 2.5             # Save button
shot 08-saved
find / -xdev -iname '*.fit' -mmin -10 2>/dev/null > /out/fit-files.txt
mkdir -p /out/fit; while read -r f; do cp "$f" /out/fit/ 2>/dev/null; done < /out/fit-files.txt
