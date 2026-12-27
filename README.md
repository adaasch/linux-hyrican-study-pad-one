# Linux on the Hyrican Study Pad One (Snapdragon 850)

Kernel patch, configuration and tools for running Debian on the Hyrican Study Pad One, a Windows on ARM tablet with Snapdragon 850 (SDM850).

Tested on one Study Pad One: Debian forky/sid, kernel 6.18.71, GNOME 50. Not tested on other devices. Hyrican ENWO Pad / EnWo Pad 1 and 2 have similar
specifications. The Huawei MateBook E 2019 ("planck") is related, the embedded controller driver and the first device tree come from there.

## Hardware support

| Hardware | State | Notes |
|---|---|---|
| Display 2880x1920 at 60 Hz, brightness | works | panel identified by EDID |
| GPU Adreno 630 | works | hardware acceleration |
| Touchscreen, power key, volume keys, lid | works | |
| Wi-Fi (WCN3990) | works | WPA3 and PMF, 270 to 420 Mbit/s measured |
| Bluetooth | works | |
| Speakers, microphones, headphones, headset with button | works | no speaker protection as in Windows |
| Front camera OV5670 | works | |
| Rear camera OV13850 with focus motor | works | 4208x3120, driver included |
| Battery, charging, clock, storage, USB | works | |
| Suspend (s2idle) | works, one open fault | about 11 mA, see "Known faults" |
| LTE | not tested | radio finds networks, no SIM available |
| IMU (accelerometer, gyroscope) | not implemented | |
| Video over USB-C | not implemented | |
| GPS | not working | no signal, probably no antenna |

## Known faults

- **Restart during suspend after a charger change.** If the charger was connected or removed since the last boot, the tablet restarted 3 to 5 minutes into suspend in 6 of 6 cases,
  otherwise in 1 of 36. Workaround: reboot after charging. Analysis: `docs/restarts.md`.
- **Higher consumption when suspending with the display on**, about 200 mA instead of 11. Worked around by `system/hyrican-screen-off`. Cause unknown. Analysis: `docs/sleep-power.md`.
- Only one camera at a time.

## Panel warning

**Initialising the panel with wrong values can damage it.** Seen on this device: the picture was heavily distorted. Afterwards
the panel flickered even with the correct driver, and it took several reboots until that stopped.

Known panel: Sharp LQ123Z1JX31. Other tablets of the product line may have a different one. The kernel reads the values from the EDID of the panel, which should cover this. Do not use fixed values
or a device tree of another device. Details: `docs/panel.md`.

## Faults found in Linux

Found while working on this tablet. State according to the sources of 2026-12-27 (mainline 7.4 development, libcamera master).

| Component | Fault | Affects | State |
|---|---|---|---|
| `sdm845.dtsi` | `i2c7` has no interconnects. SError and reset at about 8 s into the boot, or when Bluetooth is powered off | SDM845/850 devices that use i2c7 | open, patch 0017 |
| camss | no bandwidth votes on SDM845. Reset when the display goes off during a camera stream | SDM845/850 devices with cameras | open, patches 0022, 0023 |
| wcd934x | MBHC result registers are cached, headset detection always measures 0 mV | WCD9340/9341 | open, patch 0018 |
| ov5670 | wrong gain format at 2560x1440 (black picture), gain range too large | OV5670 | open, patches 0027, 0028 |
| libcamera, simple pipeline | crash when a camera is stopped while frames are processed | software ISP | open, `patches/libcamera-simple-no-frames-while-stopping.patch` |
| ath10k firmware file | feature `mfp` missing, throughput with PMF about a tenth | WCN3990 | also found by others, fix proposed. Here: `system/ath10k-mfp-bit` |
| ufs-qcom, msm DSI PHY | clocks stay enabled during suspend | SDM845/850 | fixed in mainline. For 6.18: patches 0015, 0030 |
| dispcc-sdm845 | "Enable parents for pixel clocks" (6.18.14) starts the DSI PLL before a rate is set | seen on this device | reverted here, patch 0034 |
| huawei-planck-ec (out of tree) | wrong interrupt GPIO, access too fast, I2C during resume, backlight supply stays on (1.8 W) | probably MateBook E 2019 | patches 0005, 0006, 0014, 0029 |

## Installation

Requires a running Debian on the tablet and the ability to build a kernel.

1. Backup, addresses, firmware: `docs/before-you-start.md`. The firmware is taken from the Windows partition of the tablet.
2. Kernel: `kernel/README.md`. One patch on the official 6.18.71.
3. Services and settings: `./install.sh check` compares, `sudo ./install.sh install` copies. Description: `system/README.md`.
4. By hand:
   - `sudo systemctl mask rmtfs-dir.service`, `sudo ath10k-mfp-bit install`
   - `system/initramfs-modules` into `/etc/initramfs-tools/modules`, `system/environment-libcamera` into `/etc/environment`
   - sound: `ucm2/sdm850/` to `/usr/share/alsa/ucm2/Qualcomm/sdm850/`, links as in `ucm2/conf.d-sdm845-symlinks.txt`
   - cameras: `system/build-libcamera.sh patches`
   - boot menu: `system/40_custom` with your disk id, then `sudo update-initramfs -u` and `sudo update-grub`

## Contents

| Folder | Content |
|---|---|
| `kernel/` | complete patch and config for 6.18.71 |
| `patches/` | the single changes, libcamera patches, device tree sources |
| `system/`, `bin/`, `install.sh` | services, settings, tools |
| `docs/` | preparation, panel, restarts, power consumption during suspend |
| `tools/` | measuring scripts used in `docs/` |
| `ucm2/` | sound profiles |
| `firmware-manifest.txt`, `firmware-json/` | list of required firmware with checksums and origin. The firmware is not included |

## Credits and licence

Based on [New-Wheat/Linux-for-HUAWEI-MateBook-E-2019](https://github.com/New-Wheat/Linux-for-HUAWEI-MateBook-E-2019) (embedded controller driver, device tree),
[sdm845-mainline](https://gitlab.com/sdm845-mainline/linux), the work on the Lenovo Yoga C630, and the authors named in the patches.

Kernel parts GPL-2.0, sound profiles BSD-3-Clause, own scripts and texts MIT. No warranty. Details: `LICENSE.md`.

AI models were used for analysis, code and texts: Claude (Anthropic), and DeepSeek and GLM run locally. Tests were done on the device.

*Keywords: Hyrican Study Pad One, ENWO Pad, EnWo Pad 1, ENWO Pad 2, HW8YN, HUAWEI PAK_AL09, MateBook E 2019, planck, SDM850, SDM845, Snapdragon 850, Windows on ARM,
LQ123Z1JX31, SN65DSI86, WCN3990, OV13850.*
