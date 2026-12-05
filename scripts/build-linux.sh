#!/bin/sh
# Build the Core7 kernel and install its modules into the target rootfs.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
LINUX_VERSION=${LINUX_VERSION:-6.6.21}
SRC=${LINUX_SRC:-"$OS_ROOT/vendor/linux/$LINUX_VERSION"}
BUILD=${LINUX_BUILD:-"$OS_ROOT/build/linux/$LINUX_VERSION"}
CONFIG=${CORE7_KERNEL_CONFIG:-"$OS_ROOT/kernel/configs/x86_64-hardware.config"}
ROOTFS=${ROOTFS:-"$OS_ROOT/rootfs"}
KERNEL_OUT=${KERNEL_OUT:-"$OS_ROOT/boot/vmlinuz"}
KERNEL_CC=${KERNEL_CC:-gcc}
JOBS=${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)}
HOST_PKGCONFIG=
LIBELF_STAGE="$OS_ROOT/build/host/elfutils"

if [ -n "${CORE7_LIBELF_INCLUDE:-}" ]; then
	HOST_PKGCONFIG="$OS_ROOT/scripts/host-pkg-config"
elif [ -f "$LIBELF_STAGE/usr/include/libelf.h" ]; then
	CORE7_LIBELF_INCLUDE="$LIBELF_STAGE/usr/include"
	CORE7_LIBELF_LIBDIR="$LIBELF_STAGE/usr/lib"
	CORE7_LIBELF_LIBS="-L$LIBELF_STAGE/usr/lib -lelf -l:libzstd.so.1 -l:libz.so.1"
	HOST_PKGCONFIG="$OS_ROOT/scripts/host-pkg-config"
	export CORE7_LIBELF_INCLUDE CORE7_LIBELF_LIBDIR CORE7_LIBELF_LIBS
fi

# objtool is required by RETHUNK/ORC/IBT on x86_64 and links against libelf.
if [ -z "$HOST_PKGCONFIG" ] && [ ! -f /usr/include/libelf.h ] && \
    [ ! -f /usr/local/include/libelf.h ]; then
	printf 'build-linux: host libelf development headers not found\n' >&2
	printf 'build-linux: install elfutils-devel, or set CORE7_LIBELF_INCLUDE,\n' >&2
	printf 'build-linux: CORE7_LIBELF_LIBDIR and CORE7_LIBELF_LIBS\n' >&2
	exit 1
fi

MAKE_ENV=
if [ -n "$HOST_PKGCONFIG" ]; then
	MAKE_ENV="HOSTPKG_CONFIG=$HOST_PKGCONFIG"
fi

[ -f "$SRC/Makefile" ] || {
	printf 'build-linux: missing source (run scripts/sync-linux.sh)\n' >&2
	exit 1
}
[ -f "$CONFIG" ] || {
	printf 'build-linux: missing config: %s\n' "$CONFIG" >&2
	exit 1
}
command -v "$KERNEL_CC" >/dev/null 2>&1 || {
	printf 'build-linux: host compiler not found: %s\n' "$KERNEL_CC" >&2
	exit 1
}

mkdir -p "$BUILD" "$(dirname -- "$KERNEL_OUT")" "$ROOTFS/lib/modules"
if ! cmp -s "$CONFIG" "$BUILD/.config"; then
	cp "$CONFIG" "$BUILD/.config"
	make -s -C "$SRC" O="$BUILD" CC="$KERNEL_CC" olddefconfig
fi

make -C "$SRC" O="$BUILD" CC="$KERNEL_CC" $MAKE_ENV -j"$JOBS" bzImage modules

KREL=$LINUX_VERSION
if [ -f "$BUILD/include/config/kernel.release" ]; then
	KREL=$(cat "$BUILD/include/config/kernel.release")
fi
rm -rf "$ROOTFS/lib/modules/$KREL"
make -C "$SRC" O="$BUILD" CC="$KERNEL_CC" $MAKE_ENV INSTALL_MOD_PATH="$ROOTFS" \
	INSTALL_MOD_STRIP=1 modules_install
# The build/source links point into the host build tree and are useless on
# the target.
rm -f "$ROOTFS/lib/modules/$KREL/build" "$ROOTFS/lib/modules/$KREL/source"
install -m 0644 "$BUILD/arch/x86/boot/bzImage" "$KERNEL_OUT"

if command -v depmod >/dev/null 2>&1; then
	depmod -b "$ROOTFS" "$KREL"
else
	printf 'build-linux: warning: host depmod not found; modules.dep is stale\n' >&2
fi

printf 'build-linux: installed %s and modules in %s/lib/modules/%s\n' \
	"$KERNEL_OUT" "$ROOTFS" "$KREL"
