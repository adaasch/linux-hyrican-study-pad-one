# Patches

For building use `../kernel/`, it contains all of them. Here they are single, to read and to pass on. Some comments mention notes that are not public.

| Number | What |
|---|---|
| 0002, 0007 | panel with fixed values (only a fallback now, see 0039, 0040), backlight |
| 0003 | watchdog armed early while starting |
| 0005, 0006, 0008, 0013, 0014, 0029 | controller (EC): timing, interrupt on GPIO 40, tablet mode, errors, sleep, supply of the backlight. 0005, 0006 and 0014 should also help the MateBook E 2019 |
| 0009 | clock offset in the firmware variables |
| 0010, 0024, 0027, 0028 | front camera OV5670. 0010 is undone by 0024 |
| 0011, 0018 to 0021, 0033 | headset detection and button |
| 0012, 0032 | sound: recover after errors |
| 0015, 0016 | clocks that stayed on during sleep |
| 0017 | EC bus without bandwidth votes: crash at 8 s, and when Bluetooth goes off. For all SDM845 devices that use i2c7 |
| 0022, 0023 | cameras: bandwidth votes, crash with the screen off. For all SDM845 devices |
| 0025, 0026 | rear camera, OV13850 driver |
| 0030 | display clock stayed on during sleep |
| 0031 | sensor processor: remove the node whose probe failed endlessly |
| 0034 | display clocks: undo a change of 6.18.14 that starts the PLL too early |
| 0035 to 0038 | Wi-Fi, **by others, from the ath10k list** (Tomas Paukrt, Shunsuke Nagashima, Michael Auer), not in mainline yet |
| 0039, 0040 | identify the panel by its EDID instead of fixed values |
| `libcamera-*.patch` | brightness of the rear camera, crash when a camera stops |
| `sdm850-hyrican*.dts`, `huawei-planck-ec.c` | complete files, as in the kernel. The EC driver is by NewWheat, with changes |

Patches that are in mainline in the meantime should be taken from there.
