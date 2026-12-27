#!/bin/bash
# wifi-cycles.sh LOG N PROFILE [bad] : disconnect and reconnect N times, with times. bad: a failed attempt with a wrong password before each
L=$1; N=$2; C=$3; exec >> $L 2>&1; export PATH=$PATH:/usr/sbin; now(){ date +%s%N; }; ms(){ echo $((($2-$1)/1000000)); }
s=$(date '+%F %T'); echo "=== $s $(uname -r) $C ${4:-}"; [ "$4" = bad ] && { nmcli con delete bad-test >/dev/null 2>&1; nmcli con clone "$C" bad-test >/dev/null; nmcli con modify bad-test wifi-sec.psk wrongwrong1 connection.autoconnect no; }
for i in $(seq $N); do a=$(now); nmcli dev disconnect wlan0 >/dev/null; b=$(now); x=""; [ "$4" = bad ] && { timeout 25 nmcli con up bad-test >/dev/null 2>&1; x="failed attempt $(ms $b $(now)) ms, "; b2=$(now); } || b2=$b
	timeout 45 nmcli con up "$C" >/dev/null && r=ok || r=FAILED; c=$(now); p=$(ping -q -I wlan0 -i 0.1 -c 15 -w 4 $(ip route | awk '/default.*wlan0/{print $3; exit}') | grep -oE '[0-9]+ received'); echo "$i: disconnect $(ms $a $b) ms, ${x}connect $(ms $b2 $c) ms $r, ping $p of 15, $(iw dev wlan0 station dump | awk '/MFP/{print "MFP",$2}')"; sleep 1; done
[ "$4" = bad ] && nmcli con delete bad-test >/dev/null; echo "kernel: $(journalctl -k -b --since "$s" --no-pager -o cat | grep -E 'ath10k|WARNING|Call trace' | grep -vE 'deauth|associat' | sed -E 's/([0-9a-f]{2}:){5}[0-9a-f]{2}/MAC/g' | sort | uniq -c | sort -rn | head -6 | tr '\n' ';')"; echo END
