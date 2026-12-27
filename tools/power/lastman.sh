#!/bin/bash
# lastman.sh DIR : the last steps of the processor cores, asleep from a dark and from a lit screen
mkdir -p $1; T=/sys/kernel/tracing; SC=/sys/devices/platform/soc@0/ae00000.display-subsystem/power/runtime_status; U=$(loginctl list-sessions --no-legend | awk '/seat0/{print $2;exit}')
scr(){ systemd-run --quiet --wait --pipe --collect --uid=$U --setenv=XDG_RUNTIME_DIR=/run/user/$U --setenv=DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$U/bus gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.SetActive $1 >/dev/null; }
ev="power/psci_domain_idle_enter power/psci_domain_idle_exit power/cpu_idle power/suspend_resume power/device_pm_callback_start power/device_pm_callback_end rpmh/rpmh_send_msg rpmh/rpmh_tx_done irq/irq_handler_entry"
for m in dark lit; do scr false; for i in $(seq 40); do [ $(cat $SC) = active ] && break; sleep 0.2; done; sleep 6
echo 0 > $T/tracing_on; echo 20000 > $T/buffer_size_kb; echo > $T/trace; for e in $ev; do echo 1 > $T/events/$e/enable 2>/dev/null; done; echo 1 > $T/tracing_on
[ $m = dark ] && { scr true; sleep 12; }; echo "SLEEP $m $(cat $SC)" > $T/trace_marker; date '+%F %T.%N' > $1/$m.start
cat /sys/kernel/debug/pm_genpd/power-domain-cluster/idle_states > $1/$m.g0; bash /usr/local/share/study-pad/power/timed-sleep.sh 15; cat /sys/kernel/debug/pm_genpd/power-domain-cluster/idle_states > $1/$m.g1; echo 0 > $T/tracing_on; cat $T/trace > $1/$m.trace; for e in $ev; do echo 0 > $T/events/$e/enable 2>/dev/null; done; echo > $T/trace; sleep 4; done; echo 1408 > $T/buffer_size_kb; echo 1 > $T/tracing_on; echo END > $1/done
