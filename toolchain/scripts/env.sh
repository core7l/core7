#!/bin/sh
# core7 toolchain environment.
#
#   . /path/to/toolchain/scripts/env.sh

if [ -n "${BASH_SOURCE:-}" ]; then
	_env_src=$BASH_SOURCE
elif [ -n "${ZSH_VERSION:-}" ]; then
	# shellcheck disable=SC2296
	eval '_env_src=${(%):-%x}'
else
	_env_src=$0
fi

while [ -L "$_env_src" ]; do
	_link=$(readlink -- "$_env_src")
	case $_link in
	/*) _env_src=$_link ;;
	*) _env_src=$(dirname -- "$_env_src")/$_link ;;
	esac
done
_env_dir=$(cd -- "$(dirname -- "$_env_src")" 2>/dev/null && pwd || true)

if [ -z "${CORE7_TOOLCHAIN_DIR:-}" ] && [ -n "$_env_dir" ] && [ -x "$_env_dir/core7-cc" ]; then
	CORE7_TOOLCHAIN_DIR=$(cd -- "$_env_dir/.." && pwd)
fi
: "${CORE7_TOOLCHAIN_DIR:=${HOME}/core7/toolchain}"

if [ ! -d "$CORE7_TOOLCHAIN_DIR" ]; then
	printf 'env.sh: no toolchain at %s; set CORE7_TOOLCHAIN_DIR\n' "$CORE7_TOOLCHAIN_DIR" >&2
else
	CORE7_SYSROOT=${CORE7_SYSROOT:-"$CORE7_TOOLCHAIN_DIR/x86_64-linux-musl"}
	PATH="$CORE7_TOOLCHAIN_DIR/scripts:$CORE7_TOOLCHAIN_DIR/bin:$PATH"
	export CORE7_TOOLCHAIN_DIR CORE7_SYSROOT PATH

	CC=${CC:-core7-cc}
	CXX=${CXX:-core7-c++}
	AR=${AR:-core7-ar}
	RANLIB=${RANLIB:-core7-ranlib}
	NM=${NM:-core7-nm}
	STRIP=${STRIP:-core7-strip}
	export CC CXX AR RANLIB NM STRIP
fi
unset _env_src _env_dir _link
