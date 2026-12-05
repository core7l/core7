#!/bin/sh
set -eu

HERE=$(cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(cd -- "$HERE/.." && pwd)
KERNEL=${KERNEL:-"$OS_ROOT/boot/vmlinuz"}
INITRD=${INITRD:-"$OS_ROOT/build/initramfs.img.gz"}
MEM=${QEMU_MEM:-512M}
DISK=${QEMU_DISK:-}
BIOS=${QEMU_BIOS:-}

KVM_FLAGS=""
if [ -w /dev/kvm ]; then
	KVM_FLAGS="-enable-kvm -cpu host"
fi

CMDLINE="console=ttyS0,115200 rdinit=/init quiet"
if [ "${QEMU_INSTALLER:-0}" = 1 ]; then
	CMDLINE="$CMDLINE core7.install=1"
fi

# With QEMU_DISK the firmware boots the image from the disk and the kernel and
# initramfs come from the ESP.  Otherwise boot the host-built kernel directly.
if [ -n "$DISK" ]; then
	[ -f "$DISK" ] || {
		printf 'run-qemu: missing disk image at %s\n' "$DISK" >&2
		exit 1
	}
else
	[ -f "$KERNEL" ] || {
		printf 'run-qemu: missing kernel at %s\n' "$KERNEL" >&2
		exit 1
	}
	[ -f "$INITRD" ] || {
		printf 'run-qemu: missing initramfs at %s (run make initramfs first)\n' \
		    "$INITRD" >&2
		exit 1
	}
fi
if [ -n "$BIOS" ]; then
	[ -f "$BIOS" ] || {
		printf 'run-qemu: missing firmware at %s\n' "$BIOS" >&2
		exit 1
	}
fi

# Keep the caller's extra arguments first and append the generated ones so
# "$CMDLINE" stays a single argument.
set -- "$@" -m "$MEM" -nographic -no-reboot
if [ -n "$DISK" ]; then
	set -- "$@" -drive "file=$DISK,format=raw,if=virtio"
else
	set -- "$@" -kernel "$KERNEL" -initrd "$INITRD" -append "$CMDLINE"
fi
if [ -n "$BIOS" ]; then
	set -- "$@" -bios "$BIOS"
fi

# shellcheck disable=SC2086
exec qemu-system-x86_64 $KVM_FLAGS "$@"
