#!/bin/sh
set -eu

HERE=$(cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(cd -- "$HERE/.." && pwd)
KERNEL=${KERNEL:-"$OS_ROOT/boot/vmlinuz"}
INITRD=${INITRD:-"$OS_ROOT/build/initramfs.img.gz"}
MEM=${QEMU_MEM:-512M}
DISK=${QEMU_DISK:-}
BIOS=${QEMU_BIOS:-}
VARS=${QEMU_VARS:-}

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

UEFI=0
if [ -n "$BIOS" ]; then
	[ -f "$BIOS" ] || {
		printf 'run-qemu: missing firmware at %s\n' "$BIOS" >&2
		exit 1
	}
	case "$BIOS" in
	*[Cc][Oo][Dd][Ee].fd)
		# EDK2/OVMF split firmware: the code fd must be mapped through
		# pflash together with a writable variable store.  Passing it to
		# -bios only works for a single combined image.
		if [ -z "$VARS" ]; then
			dir=$(dirname -- "$BIOS")
			for candidate in "$dir/edk2-x86_64-vars.fd" \
			    "$dir/edk2-i386-vars.fd" "$dir/OVMF_VARS.fd" \
			    "$dir/OVMF_VARS.secboot.fd"; do
				if [ -f "$candidate" ]; then
					VARS=$candidate
					break
				fi
			done
		fi
		[ -n "$VARS" ] && [ -f "$VARS" ] || {
			printf 'run-qemu: no writable UEFI varstore found; set QEMU_VARS\n' >&2
			exit 1
		}
		UEFI=1
		;;
	esac
fi

# Keep the caller's extra arguments first and append the generated ones so
# every value stays a single argument.
set -- "$@" -m "$MEM" -nographic -no-reboot
if [ -n "$DISK" ]; then
	set -- "$@" -drive "file=$DISK,format=raw,if=virtio"
else
	set -- "$@" -kernel "$KERNEL" -initrd "$INITRD" -append "$CMDLINE"
fi
if [ -n "$BIOS" ]; then
	if [ "$UEFI" = 1 ]; then
		VARSFILE="$OS_ROOT/build/qemu-uefi-vars.fd"
		if [ ! -f "$VARSFILE" ] || \
		    [ "$(wc -c < "$VARSFILE")" != "$(wc -c < "$VARS")" ]; then
			cp "$VARS" "$VARSFILE"
			chmod u+w "$VARSFILE"
		fi
		set -- "$@" -machine q35 \
		    -drive "if=pflash,format=raw,readonly=on,file=$BIOS" \
		    -drive "if=pflash,format=raw,file=$VARSFILE"
	else
		set -- "$@" -bios "$BIOS"
	fi
fi

# shellcheck disable=SC2086
exec qemu-system-x86_64 $KVM_FLAGS "$@"
