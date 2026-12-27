# Before you start

## 1. Backup

- Keep the Windows partition. The firmware files come from it.
- Copy the partitions with device specific data to another computer: `DPP`, `modemst1`, `modemst2`, `fsg`, `fsc` (`ls -l /dev/disk/by-partlabel`).

## 2. Panel

The kernel identifies the panel by its EDID. Read the warning in `panel.md` before using any other display settings.

## 3. Addresses

Wi-Fi and Bluetooth addresses stand in the device tree. The patch has examples (`02:00:00:00:00:01` and `:02`). Replace them with the addresses of the tablet, which are in the partition `DPP`:

    sudo mount -o ro /dev/disk/by-partlabel/DPP /mnt
    od -A x -t x1z /mnt/QCOM/WLAN.PROVISION
    od -A x -t x1z /mnt/QCOM/BT.PROVISION

Write them into `arch/arm64/boot/dts/qcom/sdm850-hyrican.dts`: `local-mac-address` as it is, `local-bd-address` in reversed order.

## 4. Firmware

`firmware-manifest.txt` lists every file with its checksum and origin. They belong to Qualcomm and Huawei and are not included. Source: the Windows partition,
`Windows/System32/DriverStore/FileRepository/`. Copy them to `/lib/firmware/` with the path from the list.

- The names mislead: the modem needs the package of **2020** (`qcsubsys850.inf_arm64_3b10...`), sound and compute the one of **2019**. With the modem files of 2019 Wi-Fi works,
  but the LTE radio does not go online.
- `qcdxkmsuc850.mbn`, `qcvss850.mbn` and three of the `.jsn` files are also in Debian's `firmware-lenovo` (`LENOVO/81JL`).
- `firmware-json/` has the two `.jsn` files that were changed. `hyrican.edid` is the EDID of the known panel, for reference.
- Wi-Fi calibration: `bin/make-board-2 bdwlan.bin board-2.bin` builds it from the Windows file `bdwlan.bin`. The one from Debian works as well.
- `tqftpserv` was built from https://github.com/linux-msm/tqftpserv, `pd-mapper` from https://github.com/linux-msm/pd-mapper.

## 5. Restrictions

- Do not stop or restart a remote processor or `rmtfs` at runtime, the tablet freezes.
- Do not write to the EEPROM of the embedded controller or to EFI variables whose names start with `Display`.
- There is no software protection of the speakers. Avoid full volume for longer periods.
