#!/bin/sh
# Create the persistent ext4 filesystem image used by the installer.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
ROOTFS=${ROOTFS:-"$OS_ROOT/rootfs"}
OUT=${1:-"$OS_ROOT/build/core7-rootfs.ext4"}
SIZE_MB=${CORE7_ROOTFS_SIZE_MB:-768}
FIRMWARE_DIR=${CORE7_FIRMWARE_DIR:-"$OS_ROOT/firmware/staged"}
UPDATE_PUBLIC_KEY=${CORE7_UPDATE_PUBLIC_KEY:-}
CPM_PUBLIC_KEY=${CPM_REPOSITORY_PUBLIC_KEY:-}
STAGE=$(mktemp -d "${TMPDIR:-/tmp}/core7-rootfs.XXXXXX")
TEMP="$OUT.tmp.$$"
TAR="$OUT.tmp.$$.tar"
trap 'rm -rf "$STAGE" "$TEMP" "$TAR"' EXIT HUP INT TERM

[ -d "$ROOTFS" ] || {
	printf 'mkrootfs-image: missing rootfs at %s\n' "$ROOTFS" >&2
	exit 1
}
command -v mkfs.ext4 >/dev/null 2>&1 || {
	printf 'mkrootfs-image: mkfs.ext4 is required on the build host\n' >&2
	exit 1
}

mkdir -p "$STAGE/packages" "$(dirname -- "$OUT")"
cp -a "$ROOTFS"/. "$STAGE"/
if [ -n "$UPDATE_PUBLIC_KEY" ]; then
	[ -f "$UPDATE_PUBLIC_KEY" ] || {
		printf 'mkrootfs-image: update public key not found: %s\n' \
		    "$UPDATE_PUBLIC_KEY" >&2
		exit 1
	}
	install -d "$STAGE/etc/core7"
	install -m 0644 "$UPDATE_PUBLIC_KEY" "$STAGE/etc/core7/update.pub"
fi
if [ -n "$CPM_PUBLIC_KEY" ]; then
	[ -f "$CPM_PUBLIC_KEY" ] || {
		printf 'mkrootfs-image: CPM repository public key not found: %s\n' \
		    "$CPM_PUBLIC_KEY" >&2
		exit 1
	}
	install -d "$STAGE/etc/cpm"
	install -m 0644 "$CPM_PUBLIC_KEY" "$STAGE/etc/cpm/repository.pub"
fi
# Firmware is deliberately staged from an explicit directory. Distribution
# firmware has separate licensing and hardware coverage, so it must not be
# silently copied from the build host.
if [ -d "$FIRMWARE_DIR" ]; then
	install -d "$STAGE/lib/firmware"
	cp -a "$FIRMWARE_DIR"/. "$STAGE/lib/firmware"/
fi
# These are installer payloads, not files that should be recursively embedded
# in the installed root filesystem.
rm -f "$STAGE/packages/core7-rootfs.ext4" "$STAGE/packages/core7-esp.fat" \
    "$STAGE/packages/core7-bios-boot.img" "$STAGE/packages/core7-bios-core.img"

# The image is built by an unprivileged user, so copying the staging tree with
# cp -a would leave every path owned by the build account.  Installed files
# must belong to root: a user-owned /etc/passwd is a security bug, and the
# setuid toybox multicall only works when it is owned by root rather than uid
# 1000.  Feed mkfs.ext4 a tar stream whose owner/group are forced to 0; the
# tarball input preserves modes, symlinks and the setuid bits without needing
# fakeroot or root privileges on the build host.

USED_MB=$(du -sm "$STAGE" | cut -f1)
if [ "$USED_MB" -ge "$SIZE_MB" ]; then
	printf 'mkrootfs-image: rootfs uses %s MiB, image is %s MiB\n' \
	    "$USED_MB" "$SIZE_MB" >&2
	printf 'mkrootfs-image: raise CORE7_ROOTFS_SIZE_MB\n' >&2
	exit 1
fi

tar --owner=0 --group=0 --numeric-owner -C "$STAGE" -cf "$TAR" .
truncate -s "${SIZE_MB}M" "$TEMP"
mkfs.ext4 -F -q -L CORE7_SYS -m 0 -d "$TAR" "$TEMP"
mv -f "$TEMP" "$OUT"
printf 'mkrootfs-image: wrote %s (%s MiB, label CORE7_SYS)\n' \
	"$OUT" "$SIZE_MB"
