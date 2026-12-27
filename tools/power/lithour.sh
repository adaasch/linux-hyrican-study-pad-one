#!/bin/bash
# lithour.sh LOG [SECONDS] : asleep straight from a lit screen, on battery, with the reason of every early wake-up
L=$1; T=${2:-3600}; B=/sys/class/power_supply/planck-ec-bat; SC=/sys/devices/platform/soc@0/ae00000.display-subsystem/power/runtime_status
log(){ echo "$(date '+%F %T') $*" >> $L; sync; }; bat(){ echo "$(cat $B/status) $(($(cat $B/charge_now)/1000)) mAh $(($(cat $B/voltage_now)/1000)) mV $(($(cat $B/current_now)/1000)) mA"; }
U=$(loginctl list-sessions --no-legend | awk '/seat0/{print $2;exit}')
lit(){ systemd-run --quiet --wait --pipe --collect --uid=$U --setenv=XDG_RUNTIME_DIR=/run/user/$U --setenv=DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$U/bus gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.SetActive false >/dev/null 2>&1; for i in $(seq 40); do [ $(cat $SC) = active ] && break; sleep 0.2; done; sleep 5; }
lit; q=$(cat $B/charge_now); t0=$(date +%s); log "BEFORE $(uname -r) screen $(cat $SC) $(bat)"; n=0
while r=$((t0+T-$(date +%s))); [ $r -gt 60 ] && [ $n -lt 20 ]; do lit; awk '{print $1,$6+$7}' /sys/kernel/debug/wakeup_sources > /tmp/ws.a; cp /proc/interrupts /tmp/irq.a
	bash /usr/local/share/study-pad/power/timed-sleep.sh $r; i=$(cat /sys/power/pm_wakeup_irq 2>/dev/null); n=$((n+1)); r=$((t0+T-$(date +%s)))
	log "awake, $r s left, irq ${i:-none} $(awk -v i="$i:" '$1==i{print $(NF-2),$(NF-1),$NF}' /proc/interrupts)"; done
t=$(($(date +%s)-t0)); log "AFTER $(bat) in $t s = $(( (q-$(cat $B/charge_now))*36/10/t )) mA"; echo END >> $L
