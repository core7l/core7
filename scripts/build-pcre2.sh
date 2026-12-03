#!/bin/sh
# Build PCRE2 8-bit Unicode support for the Core7 target sysroot.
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
archive=${CORE7_PCRE2_ARCHIVE:-$root/dist/pcre2-10.49.tar.bz2}
source_dir=${CORE7_PCRE2_SOURCE:-$root/build/pcre2-10.49}
build_dir=${CORE7_PCRE2_BUILD:-$root/build/core7-pcre2}

expected_sha=53c156e1ba416a20da8e65395daa132da0d80e76910424caca3fcdae7831d384
[ -f "$archive" ] || die "PCRE2 archive not found: $archive"
actual_sha=$(sha256sum "$archive" | awk '{print $1}')
[ "$actual_sha" = "$expected_sha" ] || die 'PCRE2 archive SHA256 mismatch'
[ -x "$root/toolchain/scripts/core7-cc" ] || die 'Core7 C compiler wrapper is missing'
command -v cmake >/dev/null 2>&1 || die 'cmake is required'
command -v ninja >/dev/null 2>&1 || die 'ninja is required'

if [ ! -f "$source_dir/CMakeLists.txt" ]; then
	mkdir -p "$(dirname -- "$source_dir")"
	tar -C "$(dirname -- "$source_dir")" -xf "$archive"
fi
[ -f "$source_dir/CMakeLists.txt" ] || die "PCRE2 source not found: $source_dir"

toolchain_file=$(mktemp "${TMPDIR:-/tmp}/core7-pcre2-toolchain.XXXXXX")
trap 'rm -f "$toolchain_file"' EXIT INT TERM
{
	printf '%s\n' 'set(CMAKE_SYSTEM_NAME Linux)' 'set(CMAKE_SYSTEM_PROCESSOR x86_64)'
	printf 'set(CMAKE_C_COMPILER "%s")\n' "$root/toolchain/scripts/core7-cc"
	printf 'set(CMAKE_AR "%s")\n' "$root/toolchain/scripts/core7-ar"
	printf 'set(CMAKE_RANLIB "%s")\n' "$root/toolchain/scripts/core7-ranlib"
	printf 'set(CMAKE_STRIP "%s")\n' "$root/toolchain/scripts/core7-strip"
	printf 'set(CMAKE_SYSROOT "%s")\n' "$sysroot"
	printf '%s\n' 'set(CMAKE_C_COMPILER_TARGET x86_64-linux-musl)' \
		'set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)'
} >"$toolchain_file"

rm -rf "$build_dir"
cmake -G Ninja -S "$source_dir" -B "$build_dir" \
	-DCMAKE_TOOLCHAIN_FILE="$toolchain_file" \
	-DCMAKE_INSTALL_PREFIX=/usr \
	-DCMAKE_INSTALL_LIBDIR=lib \
	-DCMAKE_INSTALL_INCLUDEDIR=include \
	-DCMAKE_BUILD_TYPE=Release \
	-DBUILD_SHARED_LIBS=ON \
	-DBUILD_STATIC_LIBS=ON \
	-DPCRE2_STATIC_PIC=ON \
	-DPCRE2_BUILD_PCRE2_8=ON \
	-DPCRE2_BUILD_PCRE2_16=OFF \
	-DPCRE2_BUILD_PCRE2_32=OFF \
	-DPCRE2_BUILD_PCRE2GREP=OFF \
	-DPCRE2_BUILD_TESTS=OFF \
	-DPCRE2_SUPPORT_JIT=OFF \
	-DPCRE2_SUPPORT_UNICODE=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_ZLIB=TRUE \
	-DCMAKE_DISABLE_FIND_PACKAGE_BZip2=TRUE
cmake --build "$build_dir"

stage=$(mktemp -d "${TMPDIR:-/tmp}/core7-pcre2-stage.XXXXXX")
trap 'rm -f "$toolchain_file"; rm -rf "$stage"' EXIT INT TERM
DESTDIR="$stage" cmake --install "$build_dir"
mkdir -p "$sysroot"
for part in bin include lib share; do
	[ -d "$stage/usr/$part" ] || continue
	mkdir -p "$sysroot/$part"
	cp -a "$stage/usr/$part/." "$sysroot/$part/"
done
for pc in "$sysroot/lib/pkgconfig"/*.pc; do
	[ -f "$pc" ] || continue
	sed -i 's|^prefix=/usr$|prefix=/|' "$pc"
done
printf '%s\n' 'Core7 PCRE2 installed into the target sysroot.'
