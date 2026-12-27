# Guide: power use asleep and deep sleep

State 2026-12-27, kernel 6.18.71-hyrican5 (the crashes and measurements are from hyrican2 to 4). Crashes asleep: `restarts.md`.

| Question | State |
|---|---|
| 1. High power use asleep | **solved with a workaround**, cause of the last part unknown |
| 2. Deepest state of the chip (`aosd`, `cxsd` = 0) | closed, not reached, saves next to nothing |

## 1. Power use asleep

### How it should be

| State, on battery | Charge used |
|---|---|
| good | 0 to 50 mAh per hour, 4.5 h in one piece: 11 mA |
| bad | about 200 mAh per hour (1.6 W), half a battery in a night |

### Causes found

| Cause | Share | Fix |
|---|---|---|
| backlight supply stayed on, GPIO 8 and 11 | about 1.8 W at the meter | patch 0029 |
| **falling asleep from a lit screen**, on battery | about 200 mA | `hyrican-screen-off.service`: screen off, 3 s, then sleep |

The second one is a workaround. Power button, power menu and lid all go to sleep with the screen on, only the idle
sleep switches it off before.

### Check in case of a high drain

1. `sudo hyrican-powerlog`: one long sleep or many short ones? `battery` or `charger`? Above 60 mA over some hours is too much.
2. `systemctl is-enabled hyrican-screen-off`, and what it did: `sudo journalctl -t hyrican-screen-off`. It has to say
   `screen suspended after N ms` or `screen already off`.
3. `uname -r`: 6.18.71-hyrican3 or newer? During sleep GPIO 8 and 11 have to be low (`tools/power/pins-in-sleep.sh`).
4. Several short sleeps: something wakes it. `/sys/bus/i2c/devices/7-0076/power/wakeup` has to be `disabled`, otherwise it wakes
   at every percent of battery.
5. Then measure, see below.

### How to measure

- **Only this is reliable: charge used in 1 h or more asleep, on battery.** Steps of 50 mAh, so 1 h tells good from bad.
- `tools/power/night.py arm` does it over night for several ways of falling asleep. It waits for the charger to be
  removed, survives crashes and ends with the power button. Log: `/var/log/night.log`.
- **The gauge shows the old value for about 10 s after waking.** Compare with the next reading, not with the first one.
- **Check the state of the screen right before falling asleep**, do not assume it:
  `/sys/devices/platform/soc@0/ae00000.display-subsystem/power/runtime_status`.
- USB power meter: good while charging is constant. With a full battery the tablet takes part of its power from the battery,
  the meter then shows too little (0.0 to 0.45 W were seen).
- Not usable: `current_now` (steps of 200 mA and more), voltage after short sleeps.
- Always repeat the known bad case and the known good case in the same series.

### Why does a lit screen matter? (open)

Compared by trace, dark against lit: supplies, RPMh votes, bandwidth, device callbacks, processor states, EC commands are
**the same**. Only two things differ:

| | screen off first | lit |
|---|---|---|
| panel power off to sleep | seconds | 36 ms |
| order | bridge, then panel power (as in Windows) | panel power, then bridge |

It was only seen on battery. On the charger the meter showed 0.3 W (lit) and 0.45 W (off).

Next steps for a real fix, each with 1 h on battery:

1. Kernel: keep the order, bridge before panel power, also in the sleep path.
2. Kernel: a pause of 1 to 3 s between display off and sleep, order unchanged.
3. How short may the pause in `hyrican-screen-off` be? Shortest tested: about 4 s from screen off to sleep.
4. Does it depend on the charger or USB, as the crashes do (`restarts.md`)? Not checked yet.

Ruled out: modem firmware, LTE radio, interface clock of the DSI PHY (a real fault, patch 0030, no effect),
graphics chip, wake-ups, processor state.

### Tools in `tools/power/`

| Script | Purpose |
|---|---|
| `night.py arm`, `run`, `stop` | series of 1 h sleeps, unattended |
| `lithour.sh LOG` | 1 h from a lit screen |
| `timed-sleep.sh SECONDS` | one sleep, woken by the clock. Switches the EC wake-up on meanwhile |
| `phases.py LOG START MINUTES MODE...` | sleeps for reading a meter |
| `litdark.sh`, `lastman.sh`, `i2cdiff.sh` | traces dark against lit: switches, processors, EC and bridge commands |
| `rails.py`, `snap.sh DIR` | which supplies are really on, state to compare. Only read |

## 2. Deepest state of the chip

`aosd` and `cxsd` in `/sys/kernel/debug/qcom_stats` stay 0. Tested without success: votes of the display controller, all
accepted PSCI values (deepest `0x4100c344`), messages to the power manager, all together. Off is 0.26 W at the meter, asleep
about 0.36 W, so there is not much to gain. Other SDM845 devices do not reach it with mainline either.

Not examined: voters of the boot firmware (GPU GMU, secure processor), and
https://github.com/derekross/omamobile/issues/867.

- **Never read 0xc3b0350 before a sleep**, the tablet dies (3 of 3).
- In `qcom_stats` only read adsp, aosd, cdsp, cxsd, modem, slpi. The others cause a kernel warning.
- Cluster value of the Yoga C630 (`0x41008244`): rejected here, ends in a lockup.

## Working on the tablet

- Block sleep while you work: `sudo systemd-run --collect --unit=awake systemd-inhibit --what=sleep:idle:handle-power-key:handle-lid-switch --mode=block sleep 7200`,
  then `sudo systemctl stop awake`. Tests started by script need `systemctl suspend -i`.
- GNOME is frozen when the system-sleep hooks run. What has to talk to GNOME belongs into a service before `sleep.target`.
- Rules for kernels and hardware: end of `restarts.md`.
