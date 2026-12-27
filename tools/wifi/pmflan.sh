#!/bin/bash
# pmflan.sh LOG PROFILE [PMF...] : Wi-Fi against the wired side of the same network, for several PMF settings.
# Server: iperf3 in its own namespace on a macvlan of the USB Ethernet, link-local IPv6, needs no address.
# PMF: 1 off, 2 if the router offers it, 3 required, s3 the same with WPA3 (sae). Temporary change, undone at the end.
L=$1; C=$2; shift 2; M=${*:-1 2 1 2}; exec >> $L 2>&1; export PATH=$PATH:/usr/sbin
E=$(basename "$(ls -d /sys/class/net/e* | head -1)")
back(){ nmcli con modify --temporary "$C" wifi-sec.pmf "$OLD" wifi-sec.key-mgmt wpa-psk; timeout 40 nmcli con up "$C" >/dev/null; ip netns pids srv 2>/dev/null | xargs -r kill; ip netns del srv 2>/dev/null; }
OLD=$(nmcli -g 802-11-wireless-security.pmf con show "$C"); trap back EXIT
ip netns del srv 2>/dev/null; ip netns add srv; ip link add mv0 link "$E" type macvlan mode bridge; ip link set mv0 netns srv; ip -n srv link set lo up; ip -n srv link set mv0 up; sleep 3
A=$(ip -n srv -6 -br addr show mv0 | grep -oE 'fe80::[0-9a-f:]+' | head -1); ip netns exec srv iperf3 -s -D >/dev/null
echo "=== $(date '+%F %T') $(uname -r) $(dmesg | grep -oE 'features [a-z,0-9-]*wowlan[a-z,0-9-]*' | tail -1) server $A"
for p in $M; do nmcli con modify --temporary "$C" wifi-sec.pmf "${p#s}" wifi-sec.key-mgmt $([ "$p" != "${p#s}" ] && echo sae || echo wpa-psk); timeout 40 nmcli con up "$C" >/dev/null || echo "connect failed"; sleep 4
	S=$(iw dev wlan0 station dump); echo "--- pmf $p: MFP $(echo "$S" | awk '/MFP/{print $2}') freq $(iw dev wlan0 link | awk '/freq/{print $2}') signal $(echo "$S" | awk '/signal:/{print $2}') rx rate $(echo "$S" | grep 'rx bitrate' | cut -d: -f2 | xargs)"
	ping -6 -q -i 0.1 -c 80 -w 15 "$A%wlan0" | tail -2 | tr '\n' ' '; echo
	for r in "" -R; do timeout 14 iperf3 -c "$A%wlan0" -t 6 -f m $r 2>&1 | awk -v d="${r:-up}" '/receiver/{printf "%s %s Mbit/s  ",d=="-R"?"to the tablet":"from the tablet",$7} /error/{print}'; done; echo
done; echo END
