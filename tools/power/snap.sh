#!/bin/bash
# snap.sh DIR : supplies, pins, clocks, power domains with the screen off, for comparing two states
mkdir -p $1; cd $1; python3 /usr/local/share/study-pad/power/rails.py 10 > rails.txt
grep -E '^ gpio' /sys/kernel/debug/gpio | sed -E 's/ +/ /g' > pins.txt
awk 'NR>3{print $1,$2,$3}' /sys/kernel/debug/clk/clk_summary > clk.txt; awk 'NR>2{print $1,$2}' /sys/kernel/debug/regulator/regulator_summary > reg.txt
cat /sys/kernel/debug/pm_genpd/pm_genpd_summary > genpd.txt; { qmicli -d qrtr://0 -p --dms-get-operating-mode; qmicli -d qrtr://0 -p --dms-get-revision; } 2>&1 | grep -E "Mode|Revision" | tee mode.txt
echo "screen $(cat /sys/devices/platform/soc@0/ae00000.display-subsystem/power/runtime_status)"; cat /sys/kernel/debug/qcom_stats/modem | tr '\n' ' '; echo
