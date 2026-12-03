#!/bin/sh
# Build GLib, GObject, GIO, GModule and GThread for the Core7 target.
set -eu

prog=${0##*/}
die() { printf '%s: %s\n' "$prog" "$*" >&2; exit 1; }

self=$0
while [ -L "$self" ]; do
	link=$(readlink -- "$self")
	case $link in
	/*) self=$link ;;
	*) self=$(dirname -- "$self")/$link ;;
	esac
done
root=$(cd -- "$(dirname -- "$self")/.." && pwd)
sysroot=${CORE7_SYSROOT:-$root/toolchain/x86_64-linux-musl}
archive=${CORE7_GLIB_ARCHIVE:-$root/dist/glib-2.90.2.tar.xz}
source_dir=${CORE7_GLIB_SOURCE:-$root/build/glib-2.90.2}
meson_source=${CORE7_MESON_SOURCE:-$root/build/meson-1.6.0}
build_dir=${CORE7_GLIB_BUILD:-$root/build/core7-glib}

expected_sha=edf473b4f5ee70a31d2410622ee605dc4a2c8c46dbc0ec53c9abbaf3960232fd
[ -f "$archive" ] || die "GLib archive not found: $archive"
actual_sha=$(sha256sum "$archive" | awk '{print $1}')
[ "$actual_sha" = "$expected_sha" ] || die 'GLib archive SHA256 mismatch'
[ -f "$meson_source/meson.py" ] || die "Meson source not found: $meson_source"
[ -f "$sysroot/lib/pkgconfig/libffi.pc" ] || die 'target libffi is missing'
[ -f "$sysroot/lib/pkgconfig/libpcre2-8.pc" ] || die 'target PCRE2 is missing'
[ -f "$sysroot/lib/pkgconfig/zlib.pc" ] || die 'target zlib is missing'
command -v python3 >/dev/null 2>&1 || die 'python3 is required for Meson'
command -v pkg-config >/dev/null 2>&1 || die 'pkg-config is required'

if [ ! -f "$source_dir/meson.build" ]; then
	mkdir -p "$(dirname -- "$source_dir")"
	tar -C "$(dirname -- "$source_dir")" -xf "$archive"
fi
[ -f "$source_dir/meson.build" ] || die "GLib source not found: $source_dir"

rm -rf "$build_dir"
mkdir -p "$build_dir"
cross_file="$build_dir/core7-cross.ini"
{
	printf '%s\n' '[binaries]'
	printf "c = '%s'\n" "$root/toolchain/scripts/core7-cc"
	printf "cpp = '%s'\n" "$root/toolchain/scripts/core7-c++"
	printf "ar = '%s'\n" "$root/toolchain/scripts/core7-ar"
	printf "strip = '%s'\n" "$root/toolchain/scripts/core7-strip"
	printf '%s\n' "pkg-config = 'pkg-config'" '' '[properties]'
	printf "sys_root = '%s'\n" "$sysroot"
	printf '%s\n' 'needs_exe_wrapper = true' '' '[host_machine]'
	printf '%s\n' "system = 'linux'" "cpu_family = 'x86_64'" "cpu = 'x86_64'" "endian = 'little'"
} >"$cross_file"

export PKG_CONFIG_SYSROOT_DIR="$sysroot"
export PKG_CONFIG_PATH="$sysroot/lib/pkgconfig:/usr/lib/pkgconfig:/usr/lib64/pkgconfig:/usr/share/pkgconfig"
unset PKG_CONFIG_LIBDIR

python3 "$meson_source/meson.py" setup "$build_dir" "$source_dir" \
	--cross-file "$cross_file" \
	--prefix=/ --libdir=lib --includedir=include --datadir=share \
	-Ddefault_library=shared \
	-Dtests=false \
	-Dinstalled_tests=false \
	-Ddocumentation=false \
	-Dman-pages=disabled \
	-Dnls=disabled \
	-Dintrospection=disabled \
	-Dlibmount=disabled \
	-Dselinux=disabled \
	-Dxattr=false \
	-Dlibelf=disabled \
	-Ddtrace=disabled \
	-Dsystemtap=disabled \
	-Dsysprof=disabled \
	-Dbsymbolic_functions=false
python3 "$meson_source/meson.py" compile -C "$build_dir"
DESTDIR="$sysroot" python3 "$meson_source/meson.py" install -C "$build_dir"
printf '%s\n' 'Core7 GLib stack installed into the target sysroot.'
