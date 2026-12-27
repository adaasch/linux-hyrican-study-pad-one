#!/bin/bash
# Rescue DSP remoteprocs whose initramfs-time auto-boot failed with
# request_firmware -2 (firmware only exists on the rootfs).
log(){ echo "dsp-rescue: $*"; }
rproc_dir(){ grep -l "^$1\$" /sys/class/remoteproc/remoteproc*/name 2>/dev/null | head -1 | xargs -r dirname; }
start_rproc(){
  local d; d=$(rproc_dir "$1"); [ -n "$d" ] || { log "$1: no such rproc"; return 1; }
  local st; st=$(cat "$d/state")
  [ "$st" = "running" ] && { log "$1 already running"; return 0; }
  log "starting $1 (was $st)"
  echo start > "$d/state" 2>/dev/null || log "$1 start failed"
}
# rproc drivers are blacklisted from udev autoload (boot-window SoC-reset
# race); load them here, calm and with the rootfs firmware available.
modprobe qcom_q6v5_pas 2>/dev/null
# pd-mapper may have died on start-limit-hit while /sys/class/remoteproc was
# still empty (2026-07-19 boot -2 forensics: the no-wifi boot). Revive it
# now that the pas rprocs exist; drop-in also sets StartLimitIntervalSec=0.
systemctl is-active -q pd-mapper || {
  systemctl reset-failed pd-mapper 2>/dev/null
  systemctl restart pd-mapper 2>/dev/null
}
# pd-mapper loads its pd maps ONCE at startup and needs /sys/class/remoteproc
# entries to exist (all five .jsn live in the shared AL09 fw dir). Wait until
# its SERVREG locator (QRTR svc 64) is live BEFORE loading the modem, so the
# modem's boot-time PDM query finds msm/modem/root_pd deterministically.
# (2026-07-04)
for i in $(seq 1 40); do
  qrtr-lookup 2>/dev/null | awk '$1==64{found=1} END{exit !found}' && break
  sleep 0.5
done
log "pd-mapper locator wait done (i=$i)"
modprobe qcom_q6v5_mss 2>/dev/null
sleep 3

start_rproc 4080000.remoteproc   # modem DSP: hosts WLAN firmware
start_rproc adsp                 # audio DSP: sound card lives here
# NEVER stop/cycle the modem DSP here: the halt fails ("port failed halt")
# glink_ssr cleanup times out and the SoC hard-freezes ~30s into boot --
# this WAS the residual boot loop (pstore forensics 2026-06-12).
# WiFi connects reliably since the PMF workaround, so just wait passively
# and at most bounce the host-side radio.
for i in 1 2 3 4; do
  sleep 20
  if nmcli -t -f DEVICE,STATE dev 2>/dev/null | grep -q "^wlan0:connected"; then
    log "wifi connected"; exit 0
  fi
  log "wifi down (attempt $i) - bouncing wifi radio (host side only)"
  nmcli radio wifi off 2>/dev/null; sleep 2; nmcli radio wifi on 2>/dev/null
done
log "wifi still down after 4 attempts (leaving DSPs untouched)"
exit 0
