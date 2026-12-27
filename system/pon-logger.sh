#!/bin/bash
# pon-logger — decode the PMIC's PON power-on/off/reset reason registers at
# every boot, so unsolicited reboots self-document their hardware cause.
#
# WHY: this device suffers from unsolicited reboots (shutdown-"reboot"
# critical-battery boot loops, suspected watchdog warm resets). The pm8998
# PON peripheral (SPMI usid 0, base 0x800, SUBTYPE 0x04 = PON GEN2 primary)
# latches IN HARDWARE why the system last cold-booted (PON_REASON1), last
# warm-reset (WARM_RESET_REASON1) and last powered off (OFF_REASON +
# POFF/FAULT/S3 detail). Logging them each boot (journal + history file)
# removes the "warm reset or power cut?" guesswork from death forensics.
#
# Register offsets + reason tables verified against downstream
# qpnp-power-on.c (msm-4.9, MiCode dipper-p-oss, drivers/input/misc/) and
# against the live SUBTYPE register. See
#
#
# READ METHOD: regmap debugfs. The 'registers' file is a sequential dump
# one "RRRR: VV" line per register; positioned reads (dd skip=) return
# nothing, so we head the first 0x8D0 lines and parse. Reads are
# non-destructive (reason registers are sticky latches, not read-to-clear).
#
# INTERPRETATION CAVEATS:
#  - Registers are event latches, not per-boot values. The diff vs the
#    previous boot's snapshot (state file) is the per-boot signal; two
#    identical consecutive events produce NO diff.
#  - A boot after a WARM reset does NOT re-latch PON_REASON1 (that one
#    only updates on a full cold PON sequence).

set -u
REGMAP=/sys/kernel/debug/regmap/0-00/registers
STATEDIR=/var/lib/pon-logger
STATE=$STATEDIR/last
HIST=$STATEDIR/history.log
TAG="pon-logger"

[ -r "$REGMAP" ] || { echo "$TAG: $REGMAP not readable (debugfs? root?)"; exit 1; }
mkdir -p "$STATEDIR"

dump=$(head -c $((0x8D0 * 9)) "$REGMAP")

reg() { # reg <hexaddr-lowercase-4digit> -> decimal value (or empty)
  local v
  v=$(awk -v r="$1:" '$1 == r {print $2; exit}' <<<"$dump")
  [ -n "$v" ] && [ "$v" != "XX" ] && echo $((16#$v))
}

# bit-name tables (downstream qpnp-power-on.c, PON GEN2), bit0 first
PON_R=(HARD_RESET SMPL RTC DC_CHG USB_CHG PON1 CBLPWR KPDPWR)
TRIG_R=(SOFT PS_HOLD PMIC_WD GP1 GP2 KPDPWR_AND_RESIN RESIN_N KPDPWR_N)
FLT1_R=(GP_FAULT0 GP_FAULT1 GP_FAULT2 GP_FAULT3 MBG_FAULT OVLO UVLO AVDD_RB)
FLT2_R=(NA NA NA FAULT_N PBS_WATCHDOG_TO PBS_NACK RESTART_PON OTST3)
S3_R=(NA NA NA NA FAULT_N PBS_WATCHDOG_TO PBS_NACK KPDPWR_ANDOR_RESIN)
OFFSEQ_R=(NA NA NA NA NA S3_RESET_SEQ FAULT_SEQ POFF_SEQ)

decode() { # decode <value> <array-name>
  local v=$1 out="" i
  local -n names=$2
  for i in 0 1 2 3 4 5 6 7; do
    [ $((v >> i & 1)) -eq 1 ] && out="${out}${out:+,}${names[$i]}"
  done
  echo "${out:-none}"
}

subtype=$(reg 0805)
if [ "${subtype:-0}" -ne 4 ] && [ "${subtype:-0}" -ne 5 ]; then
  echo "$TAG: unexpected PON subtype ${subtype:-?} (want GEN2 = 4/5), decode may be wrong"
fi

pon1=$(reg 08c0);  warm1=$(reg 08c2); poff1=$(reg 08c5); offr=$(reg 08c7)
flt1=$(reg 08c8);  flt2=$(reg 08c9);  s3r=$(reg 08ca);   softrb=$(reg 08cb)
psh=$(reg 085a)

case $((${psh:-255} & 0xf)) in
  1) pshs="WARM_RESET" ;; 4) pshs="SHUTDOWN" ;; 7) pshs="HARD_RESET" ;;
  *) pshs="type$((${psh:-255} & 0xf))" ;;
esac

line1=$(printf 'PON_REASON1=0x%02x [%s] WARM_RESET_REASON1=0x%02x [%s] OFF_REASON=0x%02x [%s]' \
  "$pon1" "$(decode "$pon1" PON_R)" "$warm1" "$(decode "$warm1" TRIG_R)" "$offr" "$(decode "$offr" OFFSEQ_R)")
line2=$(printf 'POFF_REASON1=0x%02x [%s] FAULT1=0x%02x [%s] FAULT2=0x%02x [%s] S3=0x%02x [%s] SOFT_RB=0x%02x PS_HOLD_RST_CTL=0x%02x (%s)' \
  "$poff1" "$(decode "$poff1" TRIG_R)" "$flt1" "$(decode "$flt1" FLT1_R)" \
  "$flt2" "$(decode "$flt2" FLT2_R)" "$s3r" "$(decode "$s3r" S3_R)" "$softrb" "$psh" "$pshs")

now="pon1=$pon1 warm1=$warm1 poff1=$poff1 offr=$offr flt1=$flt1 flt2=$flt2 s3=$s3r softrb=$softrb"
prev=$(cat "$STATE" 2>/dev/null || true)
if [ -z "$prev" ]; then
  diffmsg="no previous snapshot (first run)"
elif [ "$prev" = "$now" ]; then
  diffmsg="latches UNCHANGED vs previous boot (repeat of same event type, or nothing new latched)"
else
  diffmsg="latches CHANGED vs previous boot: [$prev] -> [$now]"
fi

echo "$TAG: $line1"
echo "$TAG: $line2"
echo "$TAG: $diffmsg"
# one summary line into kmsg too (dmesg correlation; loglevel 5 = notice)
printf '<5>%s: %s | %s\n' "$TAG" "$line1" "$line2" > /dev/kmsg 2>/dev/null || true

echo "$now" > "$STATE"
# history: wall clock is stale until NTP on this device -> log uptime too
printf '%s uptime=%s %s | %s | %s\n' "$(date -Is)" "$(cut -d" " -f1 /proc/uptime)" \
  "$line1" "$line2" "$diffmsg" >> "$HIST"
exit 0
