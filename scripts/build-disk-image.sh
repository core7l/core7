#!/bin/sh
# Build a UEFI-bootable raw disk image from the Core7 installer payloads.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
PARTITIONER=${PARTITIONER:-"$OS_ROOT/build/obj/core7part/core7part"}
ROOTFS_IMAGE=${ROOTFS_IMAGE:-"$OS_ROOT/build/core7-rootfs.ext4"}
ESP_IMAGE=${ESP_IMAGE:-"$OS_ROOT/build/core7-esp.fat"}
OUT=${1:-"$OS_ROOT/build/core7-uefi.img"}
DISK_SIZE_MB=${CORE7_DISK_SIZE_MB:-2048}
LAYOUT=$(mktemp "${TMPDIR:-/tmp}/core7-layout.XXXXXX")
TEMP="$OUT.tmp.$$"
trap 'rm -f "$LAYOUT" "$TEMP"' EXIT HUP INT TERM

for file in "$PARTITIONER" "$ROOTFS_IMAGE" "$ESP_IMAGE"; do
	[ -f "$file" ] || {
		printf 'build-disk-image: missing %s\n' "$file" >&2
		exit 1
	}
done

mkdir -p "$(dirname -- "$OUT")"
truncate -s "${DISK_SIZE_MB}M" "$TEMP"
"$PARTITIONER" --create-standard --esp-size 512 \
	--core7-sys-size 512 --quiet "$TEMP" >"$LAYOUT"
esp_start=$(sed -n 's/^CORE7_PART1_START=//p' "$LAYOUT")
root_start=$(sed -n 's/^CORE7_PART3_START=//p' "$LAYOUT")
[ -n "$esp_start" ] && [ -n "$root_start" ] || {
	printf 'build-disk-image: partitioner did not report start sectors\n' >&2
	exit 1
}

dd if="$ESP_IMAGE" of="$TEMP" bs=512 seek="$esp_start" \
	conv=notrunc status=none
dd if="$ROOTFS_IMAGE" of="$TEMP" bs=512 seek="$root_start" \
	conv=notrunc status=none
mv -f "$TEMP" "$OUT"
printf 'build-disk-image: wrote %s (%s MiB, UEFI/GPT/ext4)\n' \
	"$OUT" "$DISK_SIZE_MB"
