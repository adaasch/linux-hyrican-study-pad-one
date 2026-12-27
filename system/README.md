# What the services and settings are for

`MANIFEST` lists where each file goes, `../install.sh` copies them.

| File | Why |
|---|---|
| `dsp-boot-rescue`, `hyrican-rproc-late.conf` | start the modem, sound and compute processors late, from the disk. Too early ends the start in a restart. The script never stops one, that would freeze the tablet |
| `pd-mapper-override.conf`, `rmtfs-writable.conf` | Wi-Fi after every start, the modem may store its settings |
| `hexagonrpcd-needs-sensor-dsp.conf`, `stuck-service-stop-timeout.conf`, `30-hyrican-stop-timeout.conf` | no waiting for services that hang or have no device |
| `10-hyrican-watchdog.conf` | systemd feeds the watchdog, so that it stops during sleep. Needed with `qcom_wdt.early_arm=1` |
| `20-hyrican-suspend.conf` | closing the lid sends it to sleep |
| `90-hyrican-wake-policy.rules`, `90-hyrican-touchscreen-nowake.rules` | only the power key wakes it. Otherwise it wakes at every percent of battery and at every touch |
| `hyrican-screen-off` | screen off 3 s before sleep, saves about 200 mA asleep |
| `hyrican-modem-off` | LTE radio off while no SIM is inserted |
| `ath10k-mfp-bit` | tells the Wi-Fi driver that the firmware can do PMF, ten times faster on such networks |
| `mutter-no-kms-modifiers.conf`, `gdm-no-kms-modifiers.conf` | GNOME: black screen otherwise |
| `51-qdsp6-batch.conf` | sound without pops and at the right volume |
| `91-hyrican-udmabuf.rules`, `90hyrican-libcamera`, `hyrican-libcamera-check`, `camera-led-watch`, `hyrican-photo`, `build-libcamera.sh` | cameras |
| `hyrican-rtc-offset` | the firmware forgets the offset of the clock |
| `hyrican-charge-hold` | waits for 8 % with an empty battery, instead of starting and stopping in a loop |

Only for finding faults:

| File | Purpose |
|---|---|
| `hyrican-powerlog` | battery log, `sudo hyrican-powerlog` shows the use asleep and awake |
| `pon-logger`, `hyrican-bootwatch`, `hyrican-boot-ok` | reason and result of every start |
| `systemd-pstore-rotate.conf`, `hyrican-pstore-keep`, `0flightrec-initramfs-hook` | keep all crash logs, log of the first 20 s of every start |
| `hyrican-keywatch` | presses of the power key with their duration, lid. No other key |
| `hyrican-suspendtrace` | only active with the boot option `suspendtrace` |
