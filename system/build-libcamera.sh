#!/bin/sh
# Rebuild libcamera with our patches (OV13850 gain model, crash when a camera stops) and
# install it to /usr/local, next to the Debian packages.
# Usage: build-libcamera.sh <directory with libcamera-*.patch>
# Needs deb-src, python3-jinja2, python3-ply, libyaml-dev, libudev-dev, libegl-dev
# libgles-dev, libssl-dev, meson, ninja, g++. A few minutes on the tablet.
set -eu
patches=$(readlink -f "$1"); v=$(dpkg-query -W -f='${Version}' libcamera-ipa); w=$HOME/build/libcamera-$v
m=$(dpkg-architecture -qDEB_HOST_MULTIARCH)
rm -rf "$w"; mkdir -p "$w"; cd "$w"; apt-get source "libcamera=$v"; cd libcamera-*/
# Stops here if a patch does not fit, probably because libcamera contains it by now.
for p in "$patches"/libcamera-*.patch; do patch -p1 <"$p"; done
meson setup build --prefix=/usr --libdir="lib/$m" --libexecdir="libexec/$m" --sysconfdir=/etc \
	--buildtype=release -Dwerror=false -Dpipelines=simple,uvcvideo -Dipas=softisp -Dcam=disabled \
	-Ddocumentation=disabled -Dgstreamer=disabled -Dlc-compliance=disabled -Dlibunwind=disabled \
	-Dlibdw=disabled -Dpycamera=disabled -Dqcam=disabled -Dtest=false -Dtracing=disabled \
	-Dv4l2=disabled -Dapps-output-dng=disabled
nice ninja -C build
# "meson install" removes the build path. With it libcamera thinks it is not installed.
DESTDIR="$w/inst" meson install -C build --no-rebuild >/dev/null
n=$w/inst/usr/lib/$m; d=/usr/local/lib/libcamera/ipa; l=/usr/local/lib/$m
# Library and module belong together: the module is signed with a key made by this build.
# Do not strip the module, that breaks the signature.
sudo mkdir -p "$d" "$l"
sudo install -m644 "$n"/libcamera.so.*.*.* "$n"/libcamera-base.so.*.*.* "$l/"
sudo install -m755 "$n/libcamera/ipa/ipa_softisp.so" "$d/"
sudo install -m644 "$n/libcamera/ipa/ipa_softisp.so.sign" "$d/"
lib=$(dpkg-query -W -f='${db:Status-Status} ${Package}\n' 'libcamera[0-9]*' | awk '$1=="installed"{print $2}' | sort -V | tail -1)
echo "$v $lib" | sudo tee "$d/version"
sudo ldconfig
grep -q LIBCAMERA_IPA_MODULE_PATH /etc/environment || echo "LIBCAMERA_IPA_MODULE_PATH=$d" | sudo tee -a /etc/environment
echo "done, log out and in again"
