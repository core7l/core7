#!/bin/sh
# Create the persistent ext4 filesystem image used by the installer.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
ROOTFS=${ROOTFS:-"$OS_ROOT/rootfs"}
OUT=${1:-"$OS_ROOT/build/core7-rootfs.ext4"}
SIZE_MB=${CORE7_ROOTFS_SIZE_MB:-480}
FIRMWARE_DIR=${CORE7_FIRMWARE_DIR:-"$OS_ROOT/firmware/staged"}
STAGE=$(mktemp -d "${TMPDIR:-/tmp}/core7-rootfs.XXXXXX")
TEMP="$OUT.tmp.$$"
trap 'rm -rf "$STAGE" "$TEMP"' EXIT HUP INT TERM

[ -d "$ROOTFS" ] || {
	printf 'mkrootfs-image: missing rootfs at %s\n' "$ROOTFS" >&2
	exit 1
}
command -v mkfs.ext4 >/dev/null 2>&1 || {
	printf 'mkrootfs-image: mkfs.ext4 is required on the build host\n' >&2
	exit 1
}

mkdir -p "$STAGE/packages" "$(dirname -- "$OUT")"
cp -a "$ROOTFS"/. "$STAGE"/
# Firmware is deliberately staged from an explicit directory. Distribution
# firmware has separate licensing and hardware coverage, so it must not be
# silently copied from the build host.
if [ -d "$FIRMWARE_DIR" ]; then
	install -d "$STAGE/lib/firmware"
	cp -a "$FIRMWARE_DIR"/. "$STAGE/lib/firmware"/
fi
# These are installer payloads, not files that should be recursively embedded
# in the installed root filesystem.
rm -f "$STAGE/packages/core7-rootfs.ext4" "$STAGE/packages/core7-esp.fat" \
    "$STAGE/packages/core7-bios-boot.img" "$STAGE/packages/core7-bios-core.img"

USED_MB=$(du -sm "$STAGE" | cut -f1)
if [ "$USED_MB" -ge "$SIZE_MB" ]; then
	printf 'mkrootfs-image: rootfs uses %s MiB, image is %s MiB\n' \
	    "$USED_MB" "$SIZE_MB" >&2
	printf 'mkrootfs-image: raise CORE7_ROOTFS_SIZE_MB\n' >&2
	exit 1
fi

truncate -s "${SIZE_MB}M" "$TEMP"
mkfs.ext4 -F -L CORE7_SYS -m 0 -d "$STAGE" "$TEMP" >/dev/null
mv -f "$TEMP" "$OUT"
printf 'mkrootfs-image: wrote %s (%s MiB, label CORE7_SYS)\n' \
	"$OUT" "$SIZE_MB"
