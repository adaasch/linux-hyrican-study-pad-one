# Panel

Known panel: Sharp LQ123Z1JX31, 2880x1920, 358.15 MHz, EDID SHP 0x1482, connected through the bridge SN65DSI86. Other tablets of the product line may have a different one.

**Initialising a panel with wrong values can damage it.** Seen on this device: with wrong values the picture was heavily distorted. Afterwards the panel flickered
even with the correct driver, and it took several reboots until that stopped. If the picture is distorted, switch the tablet off at once (hold the power key for 10 s) and do not try again with the same values.

## How the kernel handles it

The device tree uses `edp-panel`. The kernel powers the panel, waits (`hpd-absent-delay-ms`), reads the EDID and uses its timings. For a panel in the table of `panel-edp.c` it also uses the
matching delays, for an unknown one long ones. This was tested with the known panel only. `sudo dmesg | grep -i panel` shows the result:

| Message | Meaning |
|---|---|
| `Detected SHP LQ123Z1JX31 (0x1482)` | known panel |
| `Unknown panel ABC 0x1234, using conservative timings`, after a warning with a call trace | another panel, timings from its EDID. An `EDP_PANEL_ENTRY` line with its delays removes the warning |
| `Couldn't read EDID for ID` | no answer from the panel |

## Compare before the first start (optional)

The ACPI table DSDT of the firmware contains the timings of the panel. `bin/panel-check` compares them with the known panel.

- Windows: `powershell -ExecutionPolicy Bypass -File panel-check.ps1`. Also saves the table as `dsdt.bin`. This script has not been tested on Windows.
- Otherwise: `bin/panel-check dsdt.bin`.

The names are of no use: the table contains only the name of the bridge (`SN65DSIx6`), and Windows shows the monitor as `NCP0000`.

## The EDID cannot be read

The screen stays black, the tablet can still be reached by SSH.

1. Raise `hpd-absent-delay-ms` in the node `panel` of `sdm850-hyrican.dts`, for example from 200 to 500. Without this delay reading the EDID worked only with some kernels.
2. Load the EDID from a file: `drm.edid_firmware=eDP-1:NAME`, file in `/lib/firmware/`. Only with the EDID of this very panel.
3. Fixed values in `drivers/gpu/drm/panel/panel-edp.c`, like `sharp_LQ123Z1JX31`. `panel-check` prints an entry with the timings from the DSDT. The warning above applies: only use values of the
   panel that is really fitted.

A kernel start that does not touch the panel: `patches/sdm850-hyrican-rescue.dts`, entry `hyrican-rescue` in `system/40_custom`. No display driver, text on the picture of the firmware, keyboard, Wi-Fi
and SSH.
