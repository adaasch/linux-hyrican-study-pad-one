# Kernel 6.18.71

`linux-6.18.71-hyrican.patch.xz` goes on the official kernel 6.18.71. It contains the sdm845-mainline tree (6.18.2), a merge with 6.18.71 and all changes for
the tablet. The single changes are in `../patches/`.

    wget https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.71.tar.xz
    tar xf linux-6.18.71.tar.xz && cd linux-6.18.71
    xzcat ../linux-6.18.71-hyrican.patch.xz | patch -p1
    cp ../config-6.18.71-hyrican .config && make olddefconfig

Now put your Wi-Fi and Bluetooth address into `arch/arm64/boot/dts/qcom/sdm850-hyrican.dts` (`../docs/before-you-start.md`), then:

    make -j$(nproc) Image modules dtbs
    R=$(make -s kernelrelease)
    sudo make modules_install INSTALL_MOD_STRIP=1
    sudo cp arch/arm64/boot/Image /boot/vmlinuz-$R
    sudo cp arch/arm64/boot/dts/qcom/sdm850-hyrican.dtb /boot/dtb-$R.dtb
    sudo update-initramfs -c -k $R

Add a boot entry with a `devicetree` line, as in `../system/40_custom`. Start it once first: `sudo grub-reboot ENTRY`.

The panel is identified by its EDID, see the warning in `../docs/panel.md`.

Boot options: `plymouth.enable=0` (it hung while starting),
`qcom_wdt.early_arm=1 qcom_wdt.early_timeout=30 panic=15 panic_on_oops=1` (restart instead of standing still). The watchdog option **needs**
`../system/10-hyrican-watchdog.conf`, otherwise the tablet restarts 30 s into every sleep.

Known pitfalls:

- Removing only `qcom,vmids` from a SLPI fastrpc node: every start ends at 10 s. Remove the whole node.
- `displayport-controller@ae90000` switched on: the internal display does not start.
- Without patch 0034 the display clock reports errors while starting.
- sdm845-mainline 7.1 as it is: the tablet restarts when the screen goes off.
