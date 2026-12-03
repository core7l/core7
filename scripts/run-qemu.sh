#!/bin/sh
set -eu

HERE=$(cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(cd -- "$HERE/.." && pwd)
KERNEL=${KERNEL:-"$OS_ROOT/boot/vmlinuz"}
INITRD=${INITRD:-"$OS_ROOT/build/initramfs.img.gz"}
MEM=${QEMU_MEM:-512M}

[ -f "$KERNEL" ] || { printf 'run-qemu: missing kernel at %s\n' "$KERNEL" >&2; exit 1; }
[ -f "$INITRD" ] || { printf 'run-qemu: missing initramfs at %s (run make initramfs first)\n' "$INITRD" >&2; exit 1; }

KVM_FLAGS=""
if [ -w /dev/kvm ]; then
	KVM_FLAGS="-enable-kvm -cpu host"
fi

CMDLINE="console=ttyS0,115200 rdinit=/init quiet"
if [ "${QEMU_INSTALLER:-0}" = 1 ]; then
	CMDLINE="$CMDLINE core7.install=1"
fi

# shellcheck disable=SC2086
exec qemu-system-x86_64 \
	$KVM_FLAGS \
	-kernel "$KERNEL" \
	-initrd "$INITRD" \
	-m "$MEM" \
	-nographic \
	-no-reboot \
	-append "$CMDLINE" \
	"$@"
