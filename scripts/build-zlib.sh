#!/bin/sh
# Build zlib for the Core7 target sysroot.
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
archive=${CORE7_ZLIB_ARCHIVE:-$root/dist/zlib-1.4.tar.xz}
source_dir=${CORE7_ZLIB_SOURCE:-$root/build/zlib-1.4}
stage=${CORE7_ZLIB_STAGE:-$root/build/zlib-stage}

expected_sha=4f11c512053d7bab8d9e9b89bde3575add3e4c50a383b42ef6cb837035fc5a7c
[ -f "$archive" ] || die "zlib archive not found: $archive"
actual_sha=$(sha256sum "$archive" | awk '{print $1}')
[ "$actual_sha" = "$expected_sha" ] || die 'zlib archive SHA256 mismatch'
[ -x "$root/toolchain/scripts/core7-cc" ] || die 'Core7 C compiler wrapper is missing'
command -v make >/dev/null 2>&1 || die 'make is required'

rm -rf "$source_dir" "$stage"
mkdir -p "$(dirname -- "$source_dir")"
tar -C "$(dirname -- "$source_dir")" -xf "$archive"
cd "$source_dir"
CC="$root/toolchain/scripts/core7-cc" \
AR="$root/toolchain/scripts/core7-ar" \
RANLIB="$root/toolchain/scripts/core7-ranlib" \
CFLAGS='-O2 -fPIC' \
./configure --prefix=/usr --libdir=/usr/lib
make
make DESTDIR="$stage" install

for part in include lib share; do
	[ -d "$stage/usr/$part" ] || continue
	mkdir -p "$sysroot/$part"
	cp -a "$stage/usr/$part/." "$sysroot/$part/"
done
sed -i 's|^prefix=/usr$|prefix=/|' "$sysroot/lib/pkgconfig/zlib.pc"
printf '%s\n' 'Core7 zlib installed into the target sysroot.'
