#!/bin/sh
# Build the GRUB BIOS boot chain for an installed Core7 disk.
#
# The output is a raw boot.img and a core.img with the Core7 bootstrap
# configuration embedded.  src/core7bios patches and writes them to the
# target disk, because the BIOS Boot partition LBA depends on the layout.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
BOOT_OUT=${BOOT_OUT:-"$OS_ROOT/build/core7-bios-boot.img"}
CORE_OUT=${CORE_OUT:-"$OS_ROOT/build/core7-bios-core.img"}
GRUB_BOOTSTRAP="$OS_ROOT/scripts/core7-grub-bootstrap.cfg"
GRUB_DIR=${GRUB_DIR:-}

if [ -z "$GRUB_DIR" ]; then
	for candidate in /usr/lib/grub/i386-pc /usr/lib64/grub/i386-pc \
	    /usr/share/grub/i386-pc; do
		if [ -f "$candidate/boot.img" ]; then
			GRUB_DIR=$candidate
			break
		fi
	done
fi
[ -n "$GRUB_DIR" ] && [ -f "$GRUB_DIR/boot.img" ] || {
	printf 'build-bios-image: GRUB i386-pc modules not found\n' >&2
	exit 1
}
[ -f "$GRUB_BOOTSTRAP" ] || {
	printf 'build-bios-image: missing %s\n' "$GRUB_BOOTSTRAP" >&2
	exit 1
}
command -v grub-mkimage >/dev/null 2>&1 || {
	printf 'build-bios-image: grub-mkimage not found\n' >&2
	exit 1
}

mkdir -p "$(dirname -- "$BOOT_OUT")" "$(dirname -- "$CORE_OUT")"
trap 'rm -f "$BOOT_OUT.tmp.$$" "$CORE_OUT.tmp.$$"' EXIT HUP INT TERM
cp "$GRUB_DIR/boot.img" "$BOOT_OUT.tmp.$$"
grub-mkimage -O i386-pc -o "$CORE_OUT.tmp.$$" \
	-c "$GRUB_BOOTSTRAP" -p '(hd0,gpt1)/' \
	biosdisk part_gpt fat search search_label linux normal configfile

mv -f "$BOOT_OUT.tmp.$$" "$BOOT_OUT"
mv -f "$CORE_OUT.tmp.$$" "$CORE_OUT"
printf 'build-bios-image: wrote %s and %s\n' "$BOOT_OUT" "$CORE_OUT"
