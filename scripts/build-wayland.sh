#!/bin/sh
# Build the target Wayland libraries against the Core7 musl sysroot.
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
archive=${CORE7_WAYLAND_ARCHIVE:-$root/dist/wayland-1.26.0.tar.xz}
source_dir=${CORE7_WAYLAND_SOURCE:-$root/build/wayland-1.26.0}
meson_source=${CORE7_MESON_SOURCE:-$root/build/meson-1.6.0}
libffi_prefix=${CORE7_LIBFFI_PREFIX:-$root/build/libffi-prefix}
build_dir=${CORE7_WAYLAND_BUILD:-$root/build/core7-wayland}

expected_sha=64176eaa46e4969903e286f8e5ef8331affc17fdf03ac9b58381d2b23162b7a3
[ -f "$archive" ] || die "Wayland archive not found: $archive"
actual_sha=$(sha256sum "$archive" | awk '{print $1}')
[ "$actual_sha" = "$expected_sha" ] || die "Wayland archive SHA256 mismatch"

command -v python3 >/dev/null 2>&1 || die 'python3 is required for Meson'
command -v pkg-config >/dev/null 2>&1 || die 'pkg-config is required'
[ -f "$meson_source/meson.py" ] || die "Meson source not found: $meson_source"
[ -f "$libffi_prefix/include/ffi.h" ] || die "libffi headers not found: $libffi_prefix"
[ -f "$libffi_prefix/lib/libffi.a" ] || die "libffi archive not found: $libffi_prefix"

if [ ! -f "$source_dir/meson.build" ]; then
	mkdir -p "$(dirname -- "$source_dir")"
	tar -C "$(dirname -- "$source_dir")" -xf "$archive"
fi
[ -f "$source_dir/meson.build" ] || die "Wayland source not found: $source_dir"

mkdir -p "$sysroot/include" "$sysroot/lib/pkgconfig"
install -m 0644 "$libffi_prefix/include/ffi.h" "$sysroot/include/ffi.h"
install -m 0644 "$libffi_prefix/include/ffitarget.h" "$sysroot/include/ffitarget.h"
install -m 0644 "$libffi_prefix/lib/libffi.a" "$sysroot/lib/libffi.a"
sed 's|^prefix=.*|prefix=/|' "$libffi_prefix/lib/pkgconfig/libffi.pc" \
	>"$sysroot/lib/pkgconfig/libffi.pc"

cross_file=$(mktemp "${TMPDIR:-/tmp}/core7-wayland-cross.XXXXXX")
trap 'rm -f "$cross_file"' EXIT INT TERM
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

rm -rf "$build_dir"
python3 "$meson_source/meson.py" setup "$build_dir" "$source_dir" \
	--cross-file "$cross_file" \
	--prefix=/ --libdir=lib --includedir=include --datadir=share \
	-Ddefault_library=shared \
	-Dlibraries=true \
	-Dscanner=false \
	-Dtests=false \
	-Ddocumentation=false \
	-Ddtd_validation=false
python3 "$meson_source/meson.py" compile -C "$build_dir"
DESTDIR="$sysroot" python3 "$meson_source/meson.py" install -C "$build_dir"
printf '%s\n' 'Core7 Wayland libraries installed into the target sysroot.'
