#!/bin/bash
# pt.sh on|off : one 12 s sleep with the screen on or off before, records pins 8, 11, 88, 96
R=/var/tmp/pt-$1.log; exec >$R 2>&1; T=/sys/kernel/tracing; S=/sys/devices/platform/soc@0/ae00000.display-subsystem/power/runtime_status
U=$(loginctl list-sessions --no-legend | awk '/seat0/{print $2;exit}')
scr(){ systemd-run --quiet --wait --pipe --collect --uid=$U --setenv=XDG_RUNTIME_DIR=/run/user/$U --setenv=DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$U/bus gdbus call --session --dest org.gnome.ScreenSaver --object-path /org/gnome/ScreenSaver --method org.gnome.ScreenSaver.SetActive $1 >/dev/null; }
[ $1 = on ] && scr false || scr true; w=active; [ $1 = on ] || w=suspended; for i in $(seq 60); do [ $(cat $S) = $w ] && break; sleep 0.25; done; sleep 4; echo "before: screen $(cat $S) bl_power $(cat /sys/class/backlight/planck-ec-backlight/bl_power)"
base=$(for c in /sys/class/gpio/gpiochip*; do grep -q 3400000.pinctrl $c/label && cat $c/base; done 2>/dev/null | head -1); echo "base ${base:-unknown}"
echo 0 > $T/tracing_on; echo > $T/trace; echo 8192 > $T/buffer_size_kb; echo 1 > $T/events/gpio/enable; echo 1 > $T/events/power/suspend_resume/enable; echo 1 > $T/events/regulator/regulator_disable/enable; echo 1 > $T/events/regulator/regulator_enable/enable; echo 1 > $T/tracing_on
bash /usr/local/share/study-pad/power/timed-sleep.sh 12; sleep 3; echo 0 > $T/tracing_on
grep -E "gpio_value|gpio_direction|suspend_resume|vlcm|edp" $T/trace | sed -E 's/^ *([^ ]+) .* ([0-9]+\.[0-9]+): /\2 \1 /' | grep -vE "suspend_resume: (CPU|cpu|thaw|syscore)" | cut -c1-120 | head -120
for e in gpio power/suspend_resume regulator/regulator_disable regulator/regulator_enable; do echo 0 > $T/events/$e/enable; done; echo > $T/trace; echo 1 > $T/buffer_size_kb; echo 1 > $T/tracing_on; echo END
