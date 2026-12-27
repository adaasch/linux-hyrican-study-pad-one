#!/bin/bash
# Capture SoundWire speaker-wedge evidence for the Hyrican Study Pad One.
# Run BEFORE rebooting after a wedge. Saves user-space, sysfs, and kernel state.
set -u

mkdir -p /var/tmp/study-pad
OUT=/var/tmp/study-pad/soundwire-wedge-$(date +%Y%m%d-%H%M%S)
mkdir -p "$OUT"

uname -a | tee "$OUT/uname.txt"
date -Ins | tee "$OUT/date.txt"
pactl list short sinks > "$OUT/sinks.txt" 2>&1
pactl list cards > "$OUT/cards.txt" 2>&1
wpctl status > "$OUT/wpctl-status.txt" 2>&1

for d in /sys/bus/soundwire/devices/sdw:*; do
  [ -d "$d" ] || continue
  {
    printf '%s\n' "$d"
    for f in status power/runtime_status power/control; do
      [ -r "$d/$f" ] && printf '%s=%s\n' "$f" "$(cat "$d/$f")"
    done
  }
done > "$OUT/soundwire-state.txt"

sudo journalctl -b -k -o short-precise --no-pager \
  > "$OUT/kernel-journal.txt"

grep -E 'hyrican_sdw:|hyrican_wsa:|soundwire|swrm|wsa881x|SLIM Playback|ASoC error' \
  "$OUT/kernel-journal.txt" > "$OUT/audio-evidence.txt"

printf 'Evidence saved in %s\n' "$OUT"
printf 'Attach audio-evidence.txt and keep the complete directory for follow-up.\n'
