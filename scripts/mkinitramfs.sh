#!/bin/sh
set -eu

HERE=$(cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(cd -- "$HERE/.." && pwd)
ROOTFS=${ROOTFS:-"$OS_ROOT/rootfs"}
OUT=${1:-"$OS_ROOT/build/initramfs.img.gz"}

[ -d "$ROOTFS" ] || { printf 'mkinitramfs: missing rootfs at %s\n' "$ROOTFS" >&2; exit 1; }
[ -x "$ROOTFS/init" ] || printf 'mkinitramfs: warning: %s/init is missing or not executable\n' "$ROOTFS" >&2

mkdir -p "$(dirname -- "$OUT")"

(
	cd "$ROOTFS"
	find . ! -name '.gitkeep' \
		! -path './packages/core7-rootfs.ext4' \
		! -path './packages/core7-esp.fat' -print0 \
		| LC_ALL=C sort -z \
		| cpio --null -o -H newc --owner=0:0 --quiet \
		| gzip -9 > "$OUT"
)

printf 'mkinitramfs: wrote %s\n' "$OUT"
