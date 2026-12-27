#!/bin/bash
# install.sh [check|install] : compare the files in system/ and bin/ with this computer, or copy them.
# check (default) changes nothing. install needs root, keeps replaced files in /var/backups/hyrican/
# enables the services and tells what is left to do by hand. Files and targets: system/MANIFEST
cd "$(dirname "$0")" || exit 1; M=system/MANIFEST; mode=${1:-check}; bad=0
[ "$mode" = install ] && [ "$(id -u)" != 0 ] && { echo "install needs root"; exit 1; }
while read -r src dst perm en; do
	case "$src" in ''|'#'*) continue ;; esac
	[ -f "$src" ] || { echo "MISSING HERE  $src"; bad=1; continue; }
	if cmp -s "$src" "$dst"; then st=same; elif [ -e "$dst" ]; then st=different; else st=absent; fi
	if [ "$mode" = install ] && [ $st != same ]; then
		[ $st = different ] && install -D "$dst" "/var/backups/hyrican/$(date +%F)$dst"
		install -D -m "$perm" "$src" "$dst" && echo "installed     $dst"
	elif [ "$mode" = check ] && [ $st != same ]; then echo "$(printf %-13s $st) $dst"; bad=1; fi
	if [ "${en:-no}" = enable ]; then u=$(basename "$dst")
		[ "$mode" = install ] && { systemctl daemon-reload; systemctl enable "$u"; }
		[ "$mode" = check ] && [ "$(systemctl is-enabled "$u" 2>/dev/null)" != enabled ] && { echo "not enabled   $u"; bad=1; }
	fi
done < $M
[ "$mode" = check ] && { [ $bad = 0 ] && echo "everything as in this folder"; exit $bad; }
cat <<'T'
Left to do by hand, see README.md: firmware, kernel, boot entry (system/40_custom has the disk ids of one tablet),
`systemctl mask rmtfs-dir.service`, `ath10k-mfp-bit install`, sound (ucm2/), system/initramfs-modules,
system/environment-libcamera, then `update-initramfs -u` and restart.
T
