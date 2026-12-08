#!/bin/sh
# Build a UEFI-bootable raw disk image from the Core7 installer payloads.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
PARTITIONER=${PARTITIONER:-"$OS_ROOT/build/obj/core7part/core7part"}
CORE7BIOS=${CORE7BIOS:-"$OS_ROOT/build/obj/core7bios/core7bios"}
ROOTFS_IMAGE=${ROOTFS_IMAGE:-"$OS_ROOT/build/core7-rootfs.ext4"}
ESP_IMAGE=${ESP_IMAGE:-"$OS_ROOT/build/core7-esp.fat"}
BIOS_BOOT_IMAGE=${BIOS_BOOT_IMAGE:-"$OS_ROOT/build/core7-bios-boot.img"}
BIOS_CORE_IMAGE=${BIOS_CORE_IMAGE:-"$OS_ROOT/build/core7-bios-core.img"}
OUT=${1:-"$OS_ROOT/build/core7-uefi.img"}
DISK_SIZE_MB=${CORE7_DISK_SIZE_MB:-2048}
SYS_SIZE_MB=${CORE7_SYS_SIZE_MB:-${CORE7_ROOTFS_SIZE_MB:-768}}
LAYOUT=$(mktemp "${TMPDIR:-/tmp}/core7-layout.XXXXXX")
TEMP="$OUT.tmp.$$"
trap 'rm -f "$LAYOUT" "$TEMP"' EXIT HUP INT TERM

for file in "$PARTITIONER" "$CORE7BIOS" "$ROOTFS_IMAGE" "$ESP_IMAGE" \
    "$BIOS_BOOT_IMAGE" "$BIOS_CORE_IMAGE"; do
	[ -f "$file" ] || {
		printf 'build-disk-image: missing %s\n' "$file" >&2
		exit 1
	}
done

mkdir -p "$(dirname -- "$OUT")"
truncate -s "${DISK_SIZE_MB}M" "$TEMP"
"$PARTITIONER" --create-standard --esp-size 512 \
	--core7-sys-size "$SYS_SIZE_MB" --quiet "$TEMP" >"$LAYOUT"
esp_start=$(sed -n 's/^CORE7_PART1_START=//p' "$LAYOUT")
bios_start=$(sed -n 's/^CORE7_PART2_START=//p' "$LAYOUT")
root_start=$(sed -n 's/^CORE7_PART3_START=//p' "$LAYOUT")
[ -n "$esp_start" ] && [ -n "$bios_start" ] && [ -n "$root_start" ] || {
	printf 'build-disk-image: partitioner did not report start sectors\n' >&2
	exit 1
}

dd if="$ESP_IMAGE" of="$TEMP" bs=512 seek="$esp_start" \
	conv=notrunc status=none
dd if="$ROOTFS_IMAGE" of="$TEMP" bs=512 seek="$root_start" \
	conv=notrunc status=none
"$CORE7BIOS" "$TEMP" "$bios_start" "$BIOS_BOOT_IMAGE" "$BIOS_CORE_IMAGE" \
	2048 >/dev/null
mv -f "$TEMP" "$OUT"
printf 'build-disk-image: wrote %s (%s MiB, hybrid BIOS/UEFI GPT)\n' \
	"$OUT" "$DISK_SIZE_MB"
