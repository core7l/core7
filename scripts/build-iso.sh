#!/bin/sh
# Build a hybrid BIOS/UEFI bootable Core7 installer ISO.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
INITRAMFS=${INITRAMFS:-"$OS_ROOT/build/initramfs.img.gz"}
KERNEL=${KERNEL:-"$OS_ROOT/boot/vmlinuz"}
PAYLOAD_ROOT=${PAYLOAD_ROOT:-"$OS_ROOT/rootfs/packages"}
OUT=${1:-"$OS_ROOT/build/core7-installer.iso"}
STAGE=$(mktemp -d "${TMPDIR:-/tmp}/core7-iso.XXXXXX")
trap 'rm -rf "$STAGE"' EXIT HUP INT TERM

need_file()
{
	[ -f "$1" ] || {
		printf 'build-iso: missing %s\n' "$1" >&2
		exit 1
	}
}

need_command()
{
	command -v "$1" >/dev/null 2>&1 || {
		printf 'build-iso: required command not found: %s\n' "$1" >&2
		exit 1
	}
}

need_file "$KERNEL"
need_file "$INITRAMFS"
need_file "$PAYLOAD_ROOT/core7-rootfs.ext4"
need_file "$PAYLOAD_ROOT/core7-esp.fat"
need_file "$PAYLOAD_ROOT/core7-bios-boot.img"
need_file "$PAYLOAD_ROOT/core7-bios-core.img"
need_command grub-mkrescue
need_command xorriso

mkdir -p "$STAGE/boot/grub" "$STAGE/packages" "$(dirname -- "$OUT")"
install -m 0644 "$KERNEL" "$STAGE/boot/vmlinuz"
install -m 0644 "$INITRAMFS" "$STAGE/boot/core7.initrd"
install -m 0644 "$PAYLOAD_ROOT/core7-rootfs.ext4" "$STAGE/packages/core7-rootfs.ext4"
install -m 0644 "$PAYLOAD_ROOT/core7-esp.fat" "$STAGE/packages/core7-esp.fat"
install -m 0644 "$PAYLOAD_ROOT/core7-bios-boot.img" \
	"$STAGE/packages/core7-bios-boot.img"
install -m 0644 "$PAYLOAD_ROOT/core7-bios-core.img" \
	"$STAGE/packages/core7-bios-core.img"

# Keep the .cpm packages on the ISO so the live "(U)pgrade packages" path
# uses the same payload directory as the disk installer.
for package in "$PAYLOAD_ROOT"/*.cpm; do
	[ -f "$package" ] || continue
	install -m 0644 "$package" "$STAGE/packages/"
done

cat >"$STAGE/boot/grub/grub.cfg" <<'EOF'
set timeout=5
set default=0

menuentry "Core7 installer (UEFI/BIOS)" {
    linux /boot/vmlinuz console=tty0 console=ttyS0,115200 rdinit=/init core7.install=1
    initrd /boot/core7.initrd
}

menuentry "Core7 rescue shell" {
    linux /boot/vmlinuz console=tty0 console=ttyS0,115200 rdinit=/init
    initrd /boot/core7.initrd
}
EOF

grub-mkrescue -o "$OUT" "$STAGE" >/dev/null
printf 'build-iso: wrote %s\n' "$OUT"
