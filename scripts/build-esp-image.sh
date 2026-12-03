#!/bin/sh
# Build the FAT32 EFI System Partition payload for an installed Core7 disk.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
KERNEL=${KERNEL:-"$OS_ROOT/boot/vmlinuz"}
INITRAMFS=${INITRAMFS:-"$OS_ROOT/build/initramfs.img.gz"}
OUT=${1:-"$OS_ROOT/build/core7-esp.fat"}
SIZE_MB=${CORE7_ESP_SIZE_MB:-128}
STAGE=$(mktemp -d "${TMPDIR:-/tmp}/core7-esp.XXXXXX")
EFI="$STAGE/BOOTX64.EFI"
TEMP="$OUT.tmp.$$"
trap 'rm -rf "$STAGE" "$TEMP"' EXIT HUP INT TERM

for file in "$KERNEL" "$INITRAMFS"; do
	[ -f "$file" ] || {
		printf 'build-esp-image: missing %s\n' "$file" >&2
		exit 1
	}
done
for command in grub-mkstandalone mkfs.fat mmd mcopy; do
	command -v "$command" >/dev/null 2>&1 || {
		printf 'build-esp-image: required command not found: %s\n' "$command" >&2
		exit 1
	}
done

mkdir -p "$STAGE/boot" "$(dirname -- "$OUT")"
install -m 0644 "$KERNEL" "$STAGE/vmlinuz"
install -m 0644 "$INITRAMFS" "$STAGE/core7.initrd"

cat >"$STAGE/grub.cfg" <<'EOF'
search --no-floppy --label CORE7_EFI --set=root
set timeout=3
menuentry "Core7" {
    linux /vmlinuz console=tty0 console=ttyS0,115200 rdinit=/init core7.root=LABEL=CORE7_SYS
    initrd /core7.initrd
}
EOF

grub-mkstandalone -O x86_64-efi -o "$EFI" \
	--modules="part_gpt fat ext2 search search_label linux normal configfile" \
	"boot/grub/grub.cfg=$STAGE/grub.cfg" >/dev/null

truncate -s "${SIZE_MB}M" "$TEMP"
mkfs.fat -F 32 -n CORE7_EFI "$TEMP" >/dev/null
mmd -i "$TEMP" ::/EFI ::/EFI/BOOT
mcopy -i "$TEMP" "$EFI" ::/EFI/BOOT/BOOTX64.EFI
mcopy -i "$TEMP" "$STAGE/vmlinuz" ::/vmlinuz
mcopy -i "$TEMP" "$STAGE/core7.initrd" ::/core7.initrd
mv -f "$TEMP" "$OUT"
printf 'build-esp-image: wrote %s (%s MiB, label CORE7_EFI)\n' \
	"$OUT" "$SIZE_MB"
