#!/bin/sh
# Build the target libffi prerequisite for Wayland and GLib.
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
archive=${CORE7_LIBFFI_ARCHIVE:-$root/dist/libffi-3.4.6.tar.gz}
source_dir=${CORE7_LIBFFI_SOURCE:-$root/build/libffi-3.4.6}
prefix=${CORE7_LIBFFI_PREFIX:-$root/build/libffi-prefix}

expected_sha=b0dea9df23c863a7a50e825440f3ebffabd65df1497108e5d437747843895a4e
[ -f "$archive" ] || die "libffi archive not found: $archive"
actual_sha=$(sha256sum "$archive" | awk '{print $1}')
[ "$actual_sha" = "$expected_sha" ] || die 'libffi archive SHA256 mismatch'

[ -x "$root/toolchain/scripts/core7-cc" ] || die 'Core7 C compiler wrapper is missing'
[ -x "$root/toolchain/scripts/core7-ar" ] || die 'Core7 archiver wrapper is missing'
[ -x "$root/toolchain/scripts/core7-ranlib" ] || die 'Core7 ranlib wrapper is missing'
command -v make >/dev/null 2>&1 || die 'make is required'

rm -rf "$source_dir" "$prefix"
mkdir -p "$(dirname -- "$source_dir")"
tar -C "$(dirname -- "$source_dir")" -xf "$archive"

cd "$source_dir"
CC="$root/toolchain/scripts/core7-cc" \
AR="$root/toolchain/scripts/core7-ar" \
RANLIB="$root/toolchain/scripts/core7-ranlib" \
CFLAGS='-O2 -fPIC -idirafter /usr/include -idirafter /usr/include/x86_64-linux-gnu' \
./configure --host=x86_64-linux-musl --prefix="$prefix" \
	--enable-static --disable-shared --disable-docs
make
make install
printf '%s\n' 'Core7 libffi installed into the build prefix.'
