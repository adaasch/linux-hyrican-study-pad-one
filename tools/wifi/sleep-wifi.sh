#!/bin/bash
# sleep-wifi.sh LOG N [SECONDS] : N sleeps from a lit screen, time to fall asleep, Wi-Fi after waking
L=$1; N=$2; T=${3:-20}; exec >> $L 2>&1; export PATH=$PATH:/usr/sbin; P=/usr/local/share/study-pad/power; W=/sys/bus/i2c/devices/7-0076/power/wakeup
echo "=== $(date '+%F %T') $(uname -r) charger $(cat /sys/class/power_supply/planck-ec-adp/online)"
for i in $(seq $N); do python3 $P/phases.py /tmp/lt.log 0 1 test; for k in $(seq 60); do iw dev wlan0 link | grep -q freq && break; sleep 0.5; done; sleep 2; s=$(date '+%F %T'); a=$(date +%s.%N); c=$(cat /sys/power/suspend_stats/success); rtcwake -m no -s $T >/dev/null; systemctl suspend -i
	for k in $(seq 100); do [ $(cat /sys/power/suspend_stats/success) != $c ] && break; sleep 0.2; done; w=$(date +%s.%N); for k in $(seq 100); do iw dev wlan0 link | grep -q freq && break; sleep 0.1; done; r=$(date +%s.%N); sleep 3
	e=$(journalctl -k -b --since "$s" --no-pager -o short-unix | awk '/PM: suspend entry/{print $1; exit}'); x=$(journalctl -k -b --since "$s" --no-pager -o short-unix | awk '/PM: suspend exit/{print $1; exit}')
	echo "$i: asleep $(echo "$e - $a" | bc | cut -c1-4) s after the request, Wi-Fi back $(echo "$r - $x" | bc | cut -c1-4) s after waking, $(iw dev wlan0 station dump | awk '/MFP/{print "MFP",$2}'), ping $(ping -q -I wlan0 -i 0.1 -c 20 -w 5 $(ip route | awk '/default.*wlan0/{print $3; exit}') | grep -oE '[0-9]+ received') of 20, errors $(journalctl -k -b --since "$s" --no-pager -o cat | grep -cE 'ath10k.*(fail|warn|error|crash)|WARNING|Call trace')"; done; echo END
