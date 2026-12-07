#!/bin/sh
# Build the Core7 Wayland/Mesa GUI stack into the target musl sysroot.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
SYSROOT=${CORE7_SYSROOT:-"$OS_ROOT/toolchain/x86_64-linux-musl"}
SRC_ROOT="$OS_ROOT/build/gui-src"
BUILD_ROOT="$OS_ROOT/build/gui-build"
MESON="$OS_ROOT/build/meson-1.6.0/meson.py"
JOBS=${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)}

CC="$OS_ROOT/toolchain/scripts/core7-cc"
CXX="$OS_ROOT/toolchain/scripts/core7-c++"
AR="$OS_ROOT/toolchain/scripts/core7-ar"
RANLIB="$OS_ROOT/toolchain/scripts/core7-ranlib"
STRIP="$OS_ROOT/toolchain/scripts/core7-strip"

export PYTHONPATH="$OS_ROOT/build/pydeps${PYTHONPATH:+:$PYTHONPATH}"
export PKG_CONFIG_SYSROOT_DIR="$SYSROOT"
export PKG_CONFIG_PATH="$SYSROOT/lib/pkgconfig:$SYSROOT/share/pkgconfig:/usr/lib/pkgconfig:/usr/lib64/pkgconfig:/usr/share/pkgconfig"
unset PKG_CONFIG_LIBDIR

CROSS_FILE="$BUILD_ROOT/core7-cross.txt"
LINUX_UAPI="$OS_ROOT/build/linux/6.6.21/usr/include"
mkdir -p "$BUILD_ROOT" "$SYSROOT/lib/pkgconfig" "$SYSROOT/include" "$SYSROOT/bin" "$SYSROOT/sbin"

{
	printf '[binaries]\n'
	printf "c = '%s'\n" "$CC"
	printf "cpp = '%s'\n" "$CXX"
	printf "ar = '%s'\n" "$AR"
	printf "strip = '%s'\n" "$STRIP"
	printf "pkg-config = 'pkg-config'\n"
	printf "wayland-scanner = '%s'\n\n" "$(command -v wayland-scanner)"
	printf '[built-in options]\n'
	printf "c_args = ['-I%s', '-Wno-sign-compare']\n" "$LINUX_UAPI"
	printf "cpp_args = ['-I%s']\n\n" "$LINUX_UAPI"
	printf '[properties]\n'
	printf "sys_root = '%s'\n" "$SYSROOT"
	printf "needs_exe_wrapper = true\n\n"
	printf '[host_machine]\n'
	printf "system = 'linux'\ncpu_family = 'x86_64'\ncpu = 'x86_64'\nendian = 'little'\n"
} >"$CROSS_FILE"

meson_build() {
	name=$1
	srcdir=$2
	shift 2
	bdir="$BUILD_ROOT/$name"
	[ -f "$bdir/.installed" ] && return 0
	rm -rf "$bdir"
	python3 "$MESON" setup "$bdir" "$srcdir" \
		--cross-file "$CROSS_FILE" \
		--prefix=/ --libdir=lib --includedir=include --datadir=share \
		-Ddefault_library=shared \
		-Dwerror=false \
		"$@"
	python3 "$MESON" compile -C "$bdir" -j"$JOBS"
	DESTDIR="$SYSROOT" python3 "$MESON" install -C "$bdir"
	touch "$bdir/.installed"
}

# 1. expat
if [ ! -f "$BUILD_ROOT/expat/.installed" ]; then
	rm -rf "$BUILD_ROOT/expat" && mkdir -p "$BUILD_ROOT/expat"
	(
		cd "$BUILD_ROOT/expat"
		CC="$CC" AR="$AR" RANLIB="$RANLIB" CFLAGS="-O2 -I$LINUX_UAPI" \
			"$SRC_ROOT/expat-2.6.4/configure" \
			--host=x86_64-linux-musl --prefix=/ --libdir=/lib \
			--enable-shared --disable-static --without-docbook --without-examples --without-tests
		make -j"$JOBS"
		make install DESTDIR="$SYSROOT"
	)
	touch "$BUILD_ROOT/expat/.installed"
fi

# 2. libudev-zero
if [ ! -f "$BUILD_ROOT/libudev-zero/.installed" ]; then
	mkdir -p "$BUILD_ROOT/libudev-zero"
	make -C "$SRC_ROOT/libudev-zero-1.0.3" clean >/dev/null 2>&1 || true
	make -C "$SRC_ROOT/libudev-zero-1.0.3" -j"$JOBS" \
		CC="$CC" AR="$AR" CFLAGS="-O2 -fPIC -I$LINUX_UAPI" PREFIX=/ LIBDIR=/lib INCLUDEDIR=/include
	make -C "$SRC_ROOT/libudev-zero-1.0.3" \
		PREFIX=/ LIBDIR=/lib INCLUDEDIR=/include DESTDIR="$SYSROOT" install
	touch "$BUILD_ROOT/libudev-zero/.installed"
fi

# 2b. libpciaccess
meson_build libpciaccess "$SRC_ROOT/libpciaccess-0.18.1"

# 3. libdrm
meson_build libdrm "$SRC_ROOT/libdrm-2.4.124" \
	-Dintel=enabled -Damdgpu=enabled -Dnouveau=enabled -Dradeon=enabled \
	-Dvmwgfx=disabled -Detnaviv=disabled -Dexynos=disabled -Dfreedreno=disabled \
	-Dtegra=disabled -Domap=disabled -Dvc4=disabled -Dcairo-tests=disabled \
	-Dman-pages=disabled -Dtests=false -Dudev=true

# 4. pixman
meson_build pixman "$SRC_ROOT/pixman-0.44.2" \
	-Dtests=disabled -Ddemos=disabled -Dgtk=disabled

# 5. wayland-protocols
meson_build wayland-protocols "$SRC_ROOT/wayland-protocols-1.38" \
	-Dtests=false

# 6. libxkbcommon
meson_build libxkbcommon "$SRC_ROOT/libxkbcommon-1.7.0" \
	-Denable-x11=false -Denable-docs=false -Denable-wayland=true \
	-Denable-xkbregistry=false -Denable-bash-completion=false

# 7. seatd
meson_build seatd "$SRC_ROOT/seatd-0.9.1" \
	-Dlibseat-builtin=enabled -Dserver=enabled -Dexamples=disabled -Dman-pages=disabled

# 8. libevdev
meson_build libevdev "$SRC_ROOT/libevdev-1.13.3" \
	-Dtests=disabled -Ddocumentation=disabled

# 9. mtdev
if [ ! -f "$BUILD_ROOT/mtdev/.installed" ]; then
	rm -rf "$BUILD_ROOT/mtdev" && mkdir -p "$BUILD_ROOT/mtdev"
	(
		cd "$BUILD_ROOT/mtdev"
		CC="$CC" AR="$AR" RANLIB="$RANLIB" CFLAGS="-O2 -I$LINUX_UAPI" \
			"$SRC_ROOT/mtdev-1.1.7/configure" \
			--host=x86_64-linux-musl --prefix=/ --libdir=/lib \
			--enable-shared --disable-static
		make -j"$JOBS"
		make install DESTDIR="$SYSROOT"
	)
	touch "$BUILD_ROOT/mtdev/.installed"
fi

# 10. libinput
meson_build libinput "$SRC_ROOT/libinput-1.27.0" \
	-Dlibwacom=false -Ddebug-gui=false -Dtests=false -Ddocumentation=false \
	-Dzshcompletiondir=no

# 11. Mesa (Gallium swrast/virgl/iris/crocus/nouveau, EGL/GLES2/GBM, Wayland+DRM)
meson_build mesa "$SRC_ROOT/mesa-24.3.1" \
	-Dplatforms=wayland \
	-Dgallium-drivers=softpipe,virgl,crocus,nouveau \
	-Dvulkan-drivers= \
	-Dllvm=disabled \
	-Dglvnd=disabled \
	-Dglx=disabled \
	-Degl=enabled \
	-Dgbm=enabled \
	-Dgles1=disabled \
	-Dgles2=enabled \
	-Dshared-glapi=enabled \
	-Dopengl=true \
	-Dxmlconfig=disabled \
	-Dzstd=disabled \
	-Dvalgrind=disabled \
	-Dtools=

# 11b. libdisplay-info
meson_build libdisplay-info "$SRC_ROOT/libdisplay-info-0.2.0"

# 12. wlroots
meson_build wlroots "$SRC_ROOT/wlroots-0.18.2" \
	-Dxwayland=disabled \
	-Dexamples=false \
	-Dbackends=drm,libinput \
	-Drenderers=gles2 \
	-Dallocators=gbm

# 13. tinywl compositor (from wlroots)
if [ ! -f "$SYSROOT/bin/tinywl" ]; then
	mkdir -p "$BUILD_ROOT/tinywl"
	wayland-scanner server-header \
		"$SYSROOT/share/wayland-protocols/stable/xdg-shell/xdg-shell.xml" \
		"$BUILD_ROOT/tinywl/xdg-shell-protocol.h"
	"$CC" -O2 -DWLR_USE_UNSTABLE \
		-I"$BUILD_ROOT/tinywl" -I"$SYSROOT/include" -I"$SYSROOT/include/pixman-1" \
		-I"$SYSROOT/include/wlroots-0.18" -I"$SYSROOT/include/libdrm" \
		"$SRC_ROOT/wlroots-0.18.2/tinywl/tinywl.c" \
		-o "$SYSROOT/bin/tinywl" \
		-L"$SYSROOT/lib" -lwlroots-0.18 -lwayland-server -lxkbcommon -lpixman-1 -linput -ldrm -lEGL -lGLESv2 -lgbm -lseat -ludev
fi

printf 'build-gui-stack: Mesa + wlroots + tinywl built successfully!\n'
