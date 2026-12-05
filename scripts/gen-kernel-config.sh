#!/bin/sh
# Regenerate kernel/configs/x86_64-hardware.config from x86_64_defconfig plus
# the checked-in hardware fragment.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
LINUX_VERSION=${LINUX_VERSION:-6.6.21}
SRC=${LINUX_SRC:-"$OS_ROOT/vendor/linux/$LINUX_VERSION"}
BUILD=${LINUX_BUILD:-"$OS_ROOT/build/linux/$LINUX_VERSION"}
FRAGMENT=${CORE7_KERNEL_FRAGMENT:-"$OS_ROOT/kernel/configs/x86_64-hardware.fragment"}
OUT=${CORE7_KERNEL_CONFIG_OUT:-"$OS_ROOT/kernel/configs/x86_64-hardware.config"}

[ -f "$SRC/Makefile" ] || {
	printf 'gen-kernel-config: missing source (run scripts/sync-linux.sh)\n' >&2
	exit 1
}
[ -f "$FRAGMENT" ] || {
	printf 'gen-kernel-config: missing fragment: %s\n' "$FRAGMENT" >&2
	exit 1
}

mkdir -p "$BUILD" "$(dirname -- "$OUT")"
make -s -C "$SRC" O="$BUILD" defconfig
sh "$SRC/scripts/kconfig/merge_config.sh" -m -O "$BUILD" \
	"$BUILD/.config" "$FRAGMENT"
make -s -C "$SRC" O="$BUILD" olddefconfig
cp "$BUILD/.config" "$OUT"
printf 'gen-kernel-config: wrote %s\n' "$OUT"
