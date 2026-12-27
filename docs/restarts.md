# Guide: unexpected restarts

State 2026-12-27, kernel 6.18.71-hyrican5 (the crashes and measurements are from hyrican2 to 4). Rules: see the end.

| When it dies | State |
|---|---|
| **asleep** | **open**, 7 times from 2026-12-25 to 26. Strong lead: the charger, see part 2 |
| while starting | solved 2026-12-24, none since. Part 3 |
| while shutting down | solved 2026-12-24, watch it. Part 4 |
| in normal use | never happened by itself, only after certain actions. Part 5 |

## 1. Collect data first

After an unexpected restart:

    sudo crash-evidence | tee ~/crash-$(date +%F-%H%M).txt      # the start before this one, or: crash-evidence -4
    sudo sleep-stats                                            # what crashed sleeps have in common

Both only read (`bin/`). Also note: time, charger plugged in or removed shortly before, boot menu or only
the lock screen seen. The lock screen without the boot menu is a normal wake-up, no restart.

What the sources can and cannot tell:

| Source | Good for | Trap |
|---|---|---|
| `sudo journalctl --list-boots`, `-b -1` | last action, asleep or not | without `sudo` you only see your own messages. Clock times right after a start can be wrong |
| `/var/log/hyrican-power.csv` | charger, battery, charge around it | 5 minute steps, plus every sleep and wake |
| `/var/lib/systemd/pstore/*.saved-TIME-BOOT` | kernel crash with its messages | BOOT is the start that saved it, so the one after the crash. Nothing there = the kernel had no chance |
| `/var/lib/pon-logger/history.log` | start reason of the power chip | `UNCHANGED` says nothing. `HARD_RESET` + `PS_HOLD` also after a normal restart. `KPDPWR_N` = long press of the power key |
| `/boot/efi/flight.log` | complete kernel log of the first 20 s of every start | stops when the tablet sleeps |
| `sudo hyrican-bootwatch` | hangs while starting | does not count crashes asleep, they look like a normal `restart` there |

Time of death: `crash-evidence` prints when the next kernel started. Subtract about 20 s for firmware and boot menu.

## 2. Asleep (open)

### What is known

Seven of 149 sleeps between 2026-12-24 and 27, found with `sleep-stats` on 2026-12-27.

| Asleep since | Battery | Charger | Screen before | Next kernel after |
|---|---|---|---|---|
| 25th 09:07 | 67 %, charging | plugged in 27 min before | ? | 310 s |
| 25th 11:22 | 100 % | connected, changed 48 min before | ? | 328 s |
| 25th 15:04 | 98 % | removed 13 min before | off, idle | 203 s |
| 25th 22:47 | 99 % | just removed | lit, power menu | 251 s |
| 26th 12:32 | 100 % | connected, became full 10 min before | off | 307 s |
| 26th 19:16 | 96 %, charging | plugged in 39 min before | off | 198 s |
| 26th 20:17 | 99 % | just removed | lit | 246 s |

The first one is not documented otherwise, count it as probable.

**The pattern, sleeps of 3.5 min or longer:**

| Since the last start | Died |
|---|---|
| **charger plugged in or removed** | **6 of 6** |
| charger not touched | 1 of 36 |
| **charging state changed at all** (also "charging" to "full") | **7 of 9** |
| charging state not changed | **0 of 33** |

The two survivors slept only 4 and 5 minutes. A high battery level is only a side effect: with 95 % or more and an untouched
charger 1 of 16 died. It dies 3 to 5 minutes after falling asleep, without any message.

### Next test (about 30 min, will crash the tablet)

1. Restart. Do not touch the charger. Sleep 8 min on battery. Expected: survives.
2. Plug the charger in, wait 1 min, remove it, wait 1 min. Sleep 8 min. Expected: **dies**.
3. After that start, repeat 1.

If 2 dies again, there is a reproducer, and every idea below can be tested in 10 minutes. Wake it with
`tools/power/timed-sleep.sh SECONDS`. Note that this script switches the EC wake-up on, use the setting of daily use
(`/sys/bus/i2c/devices/7-0076/power/wakeup` = `disabled`) for at least one run.

### Ideas (assessment of 2026-12-27, nothing tested yet)

Every explanation has to fit three facts: it dies after 3 to 5 minutes, not at once. Nothing is logged, so the reset comes from
below Linux. On the 26th at 12:32 the charger was not touched, the battery only went from "charging" to "full".

| Idea | For | Against |
|---|---|---|
| **1. The EC waits for an answer** to a charging event and resets the tablet. Its interrupt is off during sleep (patch 0014) | delay, "full" | dozens of battery events in one night did no harm, so only for certain events |
| **2. UCSI** (USB-C power and connection, also through the EC) is left half finished | plugging, removing, "full" | does not explain the delay |
| **3. USB controller** `a6f8800` changes its role and does not shut down properly | typical source of silent resets on this chip | does not fit "full" |
| 4. Something wakes shortly and uses a part that is off | happened twice with the EC | should also happen with battery events |
| 5. Watchdog of the firmware or EC, started by a charging event | delay | the time varies from 3 to 5 min |

1 and 2 are the most likely. One sleep on 2026-07-17 died with the wake-up clock set, EC wake-up off and the charger
connected. An alarm is not needed: 25th 15:04 and 22:47 had none.

After the reproducer above works, about 10 min each:

1. Switch off UCSI, repeat. Survives: idea 2, or 3 through it.
2. Unbind the USB controller, repeat. Separates 2 from 3.
3. EC wake-up on (`/sys/bus/i2c/devices/7-0076/power/wakeup` = `enabled`), so that events are answered at once. Survives: idea 1. Then
   "wake shortly, answer, sleep again" could be a solution.

Compare before and after a charger change: `rails.py`, `snap.sh`, `litdark.sh` in `tools/power/`, runtime status of
`a6f8800.usb`, `ucsi*`, `typec`.

Ruled out: the processor's watchdog (30 s, stopped during sleep, `10-hyrican-watchdog.conf`), the kernel version (hyrican2, 3 and
4), the modem firmware (2019, 2020 and the one without LTE), the lit screen.

If step 2 is confirmed, a restart after charging is a safe workaround.

### Older causes, fixed, how they looked

| Looked like | Cause | Fix |
|---|---|---|
| dead 30 s after falling asleep, every time | early armed watchdog, not owned by systemd | `10-hyrican-watchdog.conf` |
| dies while waking, about 3 of 30 | EC interrupt used I2C before the bus was back | patch 0014 |
| never dies, but wakes every 12 min | EC reports every percent | `90-hyrican-wake-policy.rules` |

## 3. While starting (solved)

`sudo hyrican-bootwatch`: 22 hangs, all before 2026-12-24 16:45 or on 6.18.2. None in more than 80 starts of 6.18.71 after that.
Causes that were found, in case it comes back:

| Dies at | Cause | Check |
|---|---|---|
| about 4 s | modem processor loaded too early, from the start image | `hyrican-rproc-late.conf` installed? |
| about 8 s, or when Bluetooth is switched off | EC bus without bandwidth votes | device tree has the i2c7 lines (patch 0017)? |
| about 10 s, every time | only `qcom,vmids` removed from the SLPI fastrpc node | remove the whole node |
| 7 to 9 s, hang without message | Plymouth | `plymouth.enable=0` in the options? |
| about 32 s, slow Wi-Fi | a script stopped the modem processor | never stop remote processors |
| 40 s, clean shutdown, again and again | battery almost empty | `hyrican-charge-hold` |

Rescue: boot menu entry `hyrican-rescue` (text only, no display driver, Wi-Fi and SSH), `hyrican-daily-prev`, and the
second UEFI entry.

## 4. While shutting down

Before 2026-12-24 many shutdowns froze and the watchdog restarted the tablet after 30 s, it looked like "shutdown became restart".
Most likely causes: Bluetooth without the i2c7 lines, and hanging services. If it returns: `crash-evidence` shows
"System is powering down" as the last line.

## 5. In normal use

No restart by itself is known. These actions make it restart at once, so check first whether one of them happened:

- stopping or restarting a remote processor, or `systemctl restart rmtfs`
- cameras without the bandwidth votes, when the screen goes off (patches 0022, 0023)
- Bluetooth off, on a device tree without the i2c7 lines
- reading display clock registers while the display is off, or 0xc3b0350 before a sleep
- kernel 7.1: switching the screen off and on

If it really happens without any of these:

1. `crash-evidence`. With a kernel crash there is a `dmesg-ramoops` file, `panic_on_oops=1 panic=15` restarts after 15 s.
2. Nothing logged and about 30 s of standstill before: the watchdog bit, so the kernel hung.
   Nothing logged and gone at once: a forbidden bus access, answered by the firmware. Look for what was just
   switched on or off (clock, supply, bandwidth).
3. Next time live: USB Ethernet with a Realtek r8152 adapter works (an ASIX AX88179B gets no link). Then
   `sudo dmesg -w` over SSH, or netconsole to another computer.
4. Trace into the crash log, which survives a restart: options `tp_printk no_console_suspend loglevel=8` and the events of the suspected
   part.

## Rules

- Block sleep during tests: unit `awake`, see `sleep-power.md`.
- New kernels and device trees: once with `sudo grub-reboot ENTRY`, never as default first. The panel is recognised by its EDID
  since hyrican6. Kernels with fixed values: only `sharp,lq123z1jx31`, pixel clock 358150000. Wrong values can damage the panel. Seen on this tablet: the
  picture was heavily distorted. Afterwards the panel flickered even with the correct driver, and it took several
  reboots until that stopped.
- Do not write to the EC EEPROM or the EFI variables `Display*`, that could do lasting harm.
- Change one thing at a time and write down each run at once: time, kernel, charger, battery, screen, result.
- One crash or one good run proves nothing. Count **all** sleeps, also the good ones (`sleep-stats`).
