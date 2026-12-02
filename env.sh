#!/bin/sh
# Source this file to enter the core7 clang + musl build environment:
#   . ./env.sh

if [ -n "${BASH_SOURCE:-}" ]; then
	_os_src=$BASH_SOURCE
elif [ -n "${ZSH_VERSION:-}" ]; then
	# shellcheck disable=SC2296
	eval '_os_src=${(%):-%x}'
elif [ -f "$PWD/env.sh" ] && [ -d "$PWD/toolchain" ]; then
	_os_src="$PWD/env.sh"
else
	printf 'env.sh: cd to the project root first (or source from bash/zsh)\n' >&2
	return 1 2>/dev/null || exit 1
fi

while [ -L "$_os_src" ]; do
	_link=$(readlink -- "$_os_src")
	case $_link in
	/*) _os_src=$_link ;;
	*) _os_src=$(dirname -- "$_os_src")/$_link ;;
	esac
done

CORE7_ROOT=$(cd -- "$(dirname -- "$_os_src")" && pwd)
CORE7_TOOLCHAIN_DIR="$CORE7_ROOT/toolchain"
CORE7_SYSROOT="$CORE7_TOOLCHAIN_DIR/x86_64-linux-musl"
KERNEL="$CORE7_ROOT/boot/vmlinuz"
ROOTFS="$CORE7_ROOT/rootfs"
BUILD_DIR="$CORE7_ROOT/build"

export CORE7_ROOT CORE7_TOOLCHAIN_DIR CORE7_SYSROOT KERNEL ROOTFS BUILD_DIR

if [ -n "${BASH_SOURCE:-}" ] || [ -n "${ZSH_VERSION:-}" ]; then
	. "$CORE7_TOOLCHAIN_DIR/scripts/env.sh"
else
	PATH="$CORE7_TOOLCHAIN_DIR/scripts:$CORE7_TOOLCHAIN_DIR/bin:$PATH"
	CC=${CC:-core7-cc}
	CXX=${CXX:-core7-c++}
	AR=${AR:-core7-ar}
	RANLIB=${RANLIB:-core7-ranlib}
	NM=${NM:-core7-nm}
	STRIP=${STRIP:-core7-strip}
	export PATH CC CXX AR RANLIB NM STRIP
fi

unset _os_src _link
