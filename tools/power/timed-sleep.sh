#!/bin/bash
# timed-sleep.sh SECONDS: one sleep, woken by the clock
W=/sys/bus/i2c/devices/7-0076/power/wakeup; o=$(cat $W); echo enabled > $W; rtcwake -m no -s $1 >/dev/null; c=$(cat /sys/power/suspend_stats/success); systemctl suspend -i
for i in $(seq 30); do sleep 1; [ $(cat /sys/power/suspend_stats/success) != $c ] && break; done; echo $o > $W
