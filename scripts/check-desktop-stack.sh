#!/bin/sh
# Compile/link a target smoke program against the staged desktop libraries.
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
cc=$root/toolchain/scripts/core7-cc
build=${CORE7_DESKTOP_CHECK_BUILD:-$root/build/core7-desktop-check}
rootfs=${ROOTFS:-$root/rootfs}

[ -x "$cc" ] || die 'Core7 compiler wrapper is missing'
[ -f "$sysroot/include/glib-2.0/glib.h" ] || die 'GLib headers are missing'
[ -f "$sysroot/include/wayland-client.h" ] || die 'Wayland headers are missing'
[ -f "$sysroot/lib/pkgconfig/glib-2.0.pc" ] || die 'GLib pkg-config metadata is missing'
[ -f "$sysroot/lib/pkgconfig/wayland-client.pc" ] || die 'Wayland pkg-config metadata is missing'
command -v pkg-config >/dev/null 2>&1 || die 'pkg-config is required'
command -v readelf >/dev/null 2>&1 || die 'readelf is required'

mkdir -p "$build"
source="$build/smoke.c"
binary="$build/smoke"
cat >"$source" <<'EOF'
#include <glib.h>
#include <wayland-client.h>

int main(void) {
	GString *message = g_string_new("Core7 desktop stack OK");
	struct wl_display *display = wl_display_connect(NULL);
	if (display != NULL)
		wl_display_disconnect(display);
	g_string_free(message, TRUE);
	return 0;
}
EOF

export PKG_CONFIG_SYSROOT_DIR="$sysroot"
export PKG_CONFIG_PATH="$sysroot/lib/pkgconfig:/usr/lib/pkgconfig:/usr/lib64/pkgconfig:/usr/share/pkgconfig"
unset PKG_CONFIG_LIBDIR

"$cc" $(pkg-config --cflags glib-2.0 wayland-client) "$source" \
	-o "$binary" $(pkg-config --libs glib-2.0 wayland-client)

file "$binary" | grep -q 'x86-64' || die 'smoke binary is not x86_64'
readelf -l "$binary" | grep -q '/lib/ld-musl-x86_64.so.1' || \
	die 'smoke binary has the wrong dynamic interpreter'
for needed in libglib-2.0.so.0 libwayland-client.so.0 libc.so; do
	readelf -d "$binary" | grep -q "Shared library: \[$needed\]" || \
		die "smoke binary is missing NEEDED $needed"
done

[ -L "$rootfs/lib/ld-musl-x86_64.so.1" ] || \
	die 'desktop runtime has not been staged into rootfs'
printf '%s\n' 'Core7 desktop stack target compile/link check passed.'
