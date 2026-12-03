#!/bin/sh
# Build the C++ runtime libraries used by the Core7 target toolchain.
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
root=$(cd -- "$(dirname -- "$self")" && pwd)
sysroot=${CORE7_SYSROOT:-$root/x86_64-linux-musl}
llvm_source=${CORE7_LLVM_SOURCE:-}
build_dir=${CORE7_RUNTIME_BUILD:-$root/build/core7-llvm-runtimes}

[ -n "$llvm_source" ] || die 'set CORE7_LLVM_SOURCE to an LLVM source checkout'
[ -f "$llvm_source/runtimes/CMakeLists.txt" ] || die "not an LLVM source checkout: $llvm_source"
[ -d "$sysroot" ] || die "target sysroot not found: $sysroot"
command -v cmake >/dev/null 2>&1 || die 'cmake is required'
command -v ninja >/dev/null 2>&1 || die 'ninja is required'

kernel_headers=${CORE7_KERNEL_HEADERS:-}
if [ -z "$kernel_headers" ]; then
	for candidate in /usr/src/kernel-headers-*; do
		[ -d "$candidate" ] || continue
		kernel_headers=$candidate
	done
fi
[ -n "$kernel_headers" ] && [ -d "$kernel_headers/include" ] || \
	die 'kernel UAPI headers not found (set CORE7_KERNEL_HEADERS)'

cc=$root/scripts/core7-cc
cxx=$root/scripts/core7-c++
ar=$root/scripts/core7-ar
ranlib=$root/scripts/core7-ranlib
[ -x "$cc" ] && [ -x "$cxx" ] && [ -x "$ar" ] && [ -x "$ranlib" ] || \
	die 'Core7 compiler wrappers are missing'

uapi_flags="-idirafter $kernel_headers/include -idirafter $kernel_headers/include/uapi -idirafter $kernel_headers/arch/x86/include -idirafter $kernel_headers/arch/x86/include/uapi -idirafter /usr/include -idirafter /usr/include/x86_64-linux-gnu"

mkdir -p "$build_dir"
cmake -G Ninja -S "$llvm_source/runtimes" -B "$build_dir" \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_C_COMPILER="$cc" \
	-DCMAKE_CXX_COMPILER="$cxx" \
	-DCMAKE_AR="$ar" \
	-DCMAKE_RANLIB="$ranlib" \
	-DCMAKE_SYSROOT="$sysroot" \
	-DCMAKE_INSTALL_PREFIX="$sysroot" \
	-DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
	-DCMAKE_C_FLAGS="$uapi_flags" \
	-DCMAKE_CXX_FLAGS="$uapi_flags" \
	-DCMAKE_EXE_LINKER_FLAGS='-static' \
	-DCMAKE_SHARED_LINKER_FLAGS='-fuse-ld=lld' \
	-DCMAKE_MODULE_LINKER_FLAGS='-fuse-ld=lld' \
	-DLLVM_ENABLE_RUNTIMES='libcxx;libcxxabi;libunwind' \
	-DLIBCXXABI_USE_COMPILER_RT=ON \
	-DLIBCXXABI_USE_LLVM_UNWINDER=ON \
	-DLIBCXXABI_HAS_CXA_THREAD_ATEXIT_IMPL=OFF \
	-DLIBCXX_HAS_ATOMIC_LIB=OFF \
	-DLIBCXX_ENABLE_SHARED=ON \
	-DLIBCXX_ENABLE_STATIC=ON \
	-DLIBCXXABI_ENABLE_SHARED=ON \
	-DLIBCXXABI_ENABLE_STATIC=ON \
	-DLIBUNWIND_ENABLE_SHARED=ON \
	-DLIBUNWIND_ENABLE_STATIC=ON

ninja -C "$build_dir" cxx cxxabi unwind
ninja -C "$build_dir" install-cxx install-cxxabi install-unwind
printf '%s\n' 'Core7 C++ runtimes installed into the target sysroot.'
