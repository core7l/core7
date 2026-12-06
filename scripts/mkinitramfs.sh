#!/bin/sh
# Build the Core7 initramfs.  The persistent root image is excluded, while the
# storage and HID modules needed before the root pivot are kept.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
ROOTFS=${ROOTFS:-"$OS_ROOT/rootfs"}
OUT=${1:-"$OS_ROOT/build/initramfs.img.gz"}
LINUX_VERSION=${LINUX_VERSION:-6.6.21}
KREL=${KERNELRELEASE:-}
mkdir -p "$OS_ROOT/build"
# Keep the staging tree under build/ so the normal clean rule removes it.
STAGE=$(mktemp -d "$OS_ROOT/build/initramfs-stage.XXXXXX")
trap 'rm -rf "$STAGE"' EXIT HUP INT TERM

[ -d "$ROOTFS" ] || {
	printf 'mkinitramfs: missing rootfs at %s\n' "$ROOTFS" >&2
	exit 1
}
[ -x "$ROOTFS/init" ] || \
	printf 'mkinitramfs: warning: %s/init is missing or not executable\n' \
	    "$ROOTFS" >&2

if [ -z "$KREL" ]; then
	if [ -f "$OS_ROOT/build/linux/$LINUX_VERSION/include/config/kernel.release" ]; then
		KREL=$(cat "$OS_ROOT/build/linux/$LINUX_VERSION/include/config/kernel.release")
	else
		KREL=$LINUX_VERSION
	fi
fi

mkdir -p "$(dirname -- "$OUT")"
case "$OUT" in
/*) ;;
*) OUT="$(pwd)/$OUT" ;;
esac

# Copy the rootfs into a staging tree so the boot module whitelist below does
# not include the rest of /lib/modules.
cp -a "$ROOTFS"/. "$STAGE"/
rm -rf "$STAGE/lib/modules"

if [ -n "$KREL" ] && [ -d "$ROOTFS/lib/modules/$KREL" ]; then
	MODSRC="$ROOTFS/lib/modules/$KREL"
	MODDST="$STAGE/lib/modules/$KREL"
	mkdir -p "$MODDST"
	for metadata in modules.dep modules.alias modules.builtin modules.order \
	    modules.softdep modules.devname modules.builtin.modinfo; do
		[ -f "$MODSRC/$metadata" ] && cp -a "$MODSRC/$metadata" "$MODDST/$metadata"
	done

	copy_one()
	{
		rel=$1
		if [ -f "$MODSRC/$rel" ]; then
			mkdir -p "$MODDST/$(dirname -- "$rel")"
			cp -a "$MODSRC/$rel" "$MODDST/$rel"
		fi
	}

	copy_tree()
	{
		rel=$1
		if [ -d "$MODSRC/$rel" ]; then
			mkdir -p "$MODDST/$rel"
			cp -a "$MODSRC/$rel"/. "$MODDST/$rel"/
		fi
	}

	# Resolve a module name (with or without .ko) to its path in the module
	# tree using the depmod database.
	find_module_path()
	{
		want=$(printf '%s' "$1" | tr '-' '_')
		[ -f "$MODSRC/modules.dep" ] || return 1
		while IFS= read -r line; do
			base=${line%%:*}
			name=${base##*/}
			name=${name%.ko}
			name=$(printf '%s' "$name" | tr '-' '_')
			if [ "$name" = "$want" ]; then
				printf '%s\n' "$base"
				return 0
			fi
		done < "$MODSRC/modules.dep"
		return 1
	}

	# Copy a module and all of its modules.dep dependencies.  This keeps the
	# initramfs small without guessing which helper modules are required.
	# Copy before recursing: POSIX shell functions have no local variables,
	# so the recursive call overwrites $rel.
	SEEN=
	resolve_module()
	{
		rel=$1
		case " $SEEN " in
		*" $rel "*) return 0 ;;
		esac
		SEEN="$SEEN $rel"
		copy_one "$rel"
		line=$(grep -F -m 1 "$rel:" "$MODSRC/modules.dep" 2>/dev/null || true)
		for dep in ${line#*:}; do
			resolve_module "$dep"
		done
	}

	if [ -f "$MODSRC/modules.dep" ]; then
		for name in nvme virtio_blk usb-storage uas hid-generic usbhid; do
			rel=$(find_module_path "$name" || true)
			[ -n "$rel" ] && resolve_module "$rel"
		done
	else
		for rel in \
		    kernel/drivers/nvme \
		    kernel/drivers/usb/storage \
		    kernel/drivers/hid \
		    kernel/drivers/virtio \
		    kernel/drivers/block/virtio_blk.ko \
		    kernel/drivers/input; do
			copy_tree "$rel"
		done
	fi
fi

# The installer payloads are added to the ISO separately; they must not be
# embedded recursively in the initramfs.
rm -f "$STAGE/packages/core7-rootfs.ext4" "$STAGE/packages/core7-esp.fat" \
    "$STAGE/packages/core7-bios-boot.img" "$STAGE/packages/core7-bios-core.img"

(
	cd "$STAGE"
	find . ! -name '.gitkeep' -print0 \
		| LC_ALL=C sort -z \
		| cpio --null -o -H newc --owner=0:0 --quiet \
		| gzip -9 > "$OUT"
)

printf 'mkinitramfs: wrote %s\n' "$OUT"
