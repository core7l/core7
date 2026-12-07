#!/bin/sh
# Stage the already-built desktop runtime into the persistent-root payload.
set -eu

prog=${0##*/}
die() { printf '%s: %s\n' "$prog" "$*" >&2; exit 1; }

self=$0
while [ -L "$self" ]; do
	link=$(readlink -- "$self")
	case "$link" in
	/*) self=$link ;;
	*) self=$(dirname -- "$self")/$link ;;
	esac
done
root=$(cd -- "$(dirname -- "$self")/.." && pwd)
sysroot=${CORE7_SYSROOT:-$root/toolchain/x86_64-linux-musl}
rootfs=${ROOTFS:-$root/rootfs}

[ -d "$sysroot/lib" ] || die "target library directory not found: $sysroot/lib"
[ -d "$rootfs" ] || die "rootfs not found: $rootfs"
command -v find >/dev/null 2>&1 || die 'find is required'
command -v readelf >/dev/null 2>&1 || die 'readelf is required'

install -d "$rootfs/lib" "$rootfs/usr/bin" "$rootfs/usr/libexec"

# Copy shared objects and their symlinks only. Headers, archives, pkg-config
# files and build tools stay in the build sysroot and never enter the image.
find "$sysroot/lib" -maxdepth 1 \( -type f -o -type l \) \
	-name 'lib*.so*' -exec cp -a {} "$rootfs/lib/" \;

if [ -d "$sysroot/lib/dri" ]; then
	install -d "$rootfs/lib/dri"
	cp -a "$sysroot/lib/dri"/. "$rootfs/lib/dri/"
fi

for gui_bin in tinywl; do
	if [ -x "$sysroot/bin/$gui_bin" ]; then
		install -m 0755 "$sysroot/bin/$gui_bin" "$rootfs/usr/bin/$gui_bin"
	fi
done
if [ -x "$sysroot/bin/seatd" ]; then
	install -d "$rootfs/usr/sbin"
	install -m 0755 "$sysroot/bin/seatd" "$rootfs/usr/sbin/seatd"
fi

# The target compiler emits the musl interpreter as /lib/ld-musl-x86_64.so.1.
# The sysroot's libc.so is that interpreter for this tree, so expose the
# canonical runtime name without duplicating the loader binary.
ln -sfn libc.so "$rootfs/lib/ld-musl-x86_64.so.1"

for tool in gio gapplication gsettings; do
	if [ -x "$sysroot/bin/$tool" ]; then
		install -m 0755 "$sysroot/bin/$tool" "$rootfs/usr/bin/$tool"
	fi
done
if [ -x "$sysroot/libexec/gio-launch-desktop" ]; then
	install -m 0755 "$sysroot/libexec/gio-launch-desktop" \
		"$rootfs/usr/libexec/gio-launch-desktop"
fi

for executable in "$rootfs/usr/bin/gio" "$rootfs/usr/bin/gapplication" \
	"$rootfs/usr/bin/gsettings" "$rootfs/usr/libexec/gio-launch-desktop"; do
	[ -x "$executable" ] || continue
	interpreter=$(readelf -l "$executable" | awk '/Requesting program interpreter:/ {gsub(/[][]/, "", $NF); print $NF}')
	[ "$interpreter" = '/lib/ld-musl-x86_64.so.1' ] || \
		die "unexpected interpreter in $executable: ${interpreter:-missing}"
done

printf '%s\n' 'Core7 desktop runtime staged into the rootfs.'
