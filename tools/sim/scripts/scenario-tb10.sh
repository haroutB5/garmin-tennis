# Tiebreak to 10: pick the format, play to 9-9, then 11-9; summary; save.
wtap 227 255 1.5             # Format row
drag 227 380 120             # scroll the list
shot 01-format-menu-scrolled
wtap 227 245 1.5             # "Tiebreak to 10"
shot 02-setup-tb10
wtap 227 150 2               # Start match
for i in $(seq 1 9); do me 1; opp 1; done
shot 03-tb10-9-9
me 1
shot 04-tb10-10-9
me 1                         # 11-9: match over -> summary
sleep 1
shot 05-summary
wtap 227 227 1.5             # tap summary -> finish menu
shot 06-finish-menu
wtap 227 150 2.5             # Save
shot 07-saved
find / -xdev -iname '*.fit' -mmin -10 2>/dev/null > /out/fit-files.txt
mkdir -p /out/fit; while read -r f; do cp "$f" /out/fit/ 2>/dev/null; done < /out/fit-files.txt
