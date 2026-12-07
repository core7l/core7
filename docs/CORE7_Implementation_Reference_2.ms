.\" Appendix E — Build, boot, image, and release scripts
.H1 "Appendix E — Build, boot, image, and release scripts"
These script listings are the exact build, boot, image, firmware, test, and release helpers used by the repository. They are printed compactly for review and audit.

.H2 "File: scripts/build-bios-image.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Build the GRUB BIOS boot chain for an installed Core7 disk.
\&#
\&# The output is a raw boot.img and a core.img with the Core7 bootstrap
\&# configuration embedded.  src/core7bios patches and writes them to the
\&# target disk, because the BIOS Boot partition LBA depends on the layout.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&BOOT_OUT=${BOOT_OUT:-"$OS_ROOT/build/core7-bios-boot.img"}
\&CORE_OUT=${CORE_OUT:-"$OS_ROOT/build/core7-bios-core.img"}
\&GRUB_BOOTSTRAP="$OS_ROOT/scripts/core7-grub-bootstrap.cfg"
\&GRUB_DIR=${GRUB_DIR:-}
\&
\&if [ -z "$GRUB_DIR" ]; then
\&	for candidate in /usr/lib/grub/i386-pc /usr/lib64/grub/i386-pc \\
\&	    /usr/share/grub/i386-pc; do
\&		if [ -f "$candidate/boot.img" ]; then
\&			GRUB_DIR=$candidate
\&			break
\&		fi
\&	done
\&fi
\&[ -n "$GRUB_DIR" ] && [ -f "$GRUB_DIR/boot.img" ] || {
\&	printf 'build-bios-image: GRUB i386-pc modules not found\\n' >&2
\&	exit 1
\&}
\&[ -f "$GRUB_BOOTSTRAP" ] || {
\&	printf 'build-bios-image: missing %s\\n' "$GRUB_BOOTSTRAP" >&2
\&	exit 1
\&}
\&command -v grub-mkimage >/dev/null 2>&1 || {
\&	printf 'build-bios-image: grub-mkimage not found\\n' >&2
\&	exit 1
\&}
\&
\&mkdir -p "$(dirname -- "$BOOT_OUT")" "$(dirname -- "$CORE_OUT")"
\&trap 'rm -f "$BOOT_OUT.tmp.$$" "$CORE_OUT.tmp.$$"' EXIT HUP INT TERM
\&cp "$GRUB_DIR/boot.img" "$BOOT_OUT.tmp.$$"
\&grub-mkimage -O i386-pc -o "$CORE_OUT.tmp.$$" \\
\&	-c "$GRUB_BOOTSTRAP" -p '(hd0,gpt1)/' \\
\&	biosdisk part_gpt fat search search_label linux normal configfile
\&
\&mv -f "$BOOT_OUT.tmp.$$" "$BOOT_OUT"
\&mv -f "$CORE_OUT.tmp.$$" "$CORE_OUT"
\&printf 'build-bios-image: wrote %s and %s\\n' "$BOOT_OUT" "$CORE_OUT"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/build-cpm-repo.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&set -eu
\&
\&HERE=$(cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(cd -- "$HERE/.." && pwd)
\&CPM=${CPM:-"$OS_ROOT/build/host/cpm"}
\&REPO=${CPM_REPO:-"$OS_ROOT/dist/cpm/repo"}
\&VERSION=${CPM_VERSION:-7.6-1}
\&PORTS=$(find "$OS_ROOT/ports" -mindepth 2 -maxdepth 2 -name Makefile \\
\&	-print | sed 's#^.*/ports/##; s#/Makefile$##' | LC_ALL=C sort)
\&
\&test -x "$CPM" || {
\&	printf 'build-cpm-repo: missing %s (run make cpm first)\\n' "$CPM" >&2
\&	exit 1
\&}
\&mkdir -p "$(dirname -- "$REPO")"
\&TEMP=$(mktemp -d "${REPO}.tmp.XXXXXX")
\&trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
\&
\&printf '# core7 cpm repository\\n# name version archive size sha256\\n' > "$TEMP/INDEX"
\&PACKAGE_COUNT=0
\&for port in $PORTS; do
\&	if grep -Eq '^NO_PACKAGE[[:space:]]*=[[:space:]]*yes[[:space:]]*$' \\
\&	    "$OS_ROOT/ports/$port/Makefile"; then
\&		printf 'build-cpm-repo: skipping boot-only port %s\\n' "$port" >&2
\&		continue
\&	fi
\&	stage=$(mktemp -d "$TEMP/stage.XXXXXX")
\&	make -s -C "$OS_ROOT/ports/$port" install DESTDIR="$stage"
\&	archive="$TEMP/$port-$VERSION.cpm"
\&	"$CPM" pack "$port" "$VERSION" "$stage" "$archive"
\&	size=$(wc -c < "$archive")
\&	digest=$(sha256sum "$archive" | awk '{print $1}')
\&	printf '%s %s %s %s %s\\n' "$port" "$VERSION" "$(basename -- "$archive")" "$size" "$digest" \\
\&		>> "$TEMP/INDEX"
\&	PACKAGE_COUNT=$((PACKAGE_COUNT + 1))
\&	rm -rf "$stage"
\&done
\&rm -rf "$REPO"
\&mv "$TEMP" "$REPO"
\&trap - EXIT HUP INT TERM
\&
\&if [ -n "${CPM_SIGNING_KEY:-}" ]; then
\&	command -v openssl >/dev/null 2>&1 || {
\&		printf 'build-cpm-repo: openssl is required to sign INDEX\\n' >&2
\&		exit 1
\&	}
\&	[ -f "$CPM_SIGNING_KEY" ] || {
\&		printf 'build-cpm-repo: signing key not found: %s\\n' "$CPM_SIGNING_KEY" >&2
\&		exit 1
\&	}
\&	openssl dgst -sha256 -sign "$CPM_SIGNING_KEY" \\
\&		-out "$REPO/INDEX.sig" "$REPO/INDEX"
\&else
\&	printf 'build-cpm-repo: warning: INDEX is unsigned; set CPM_SIGNING_KEY for release output\\n' >&2
\&fi
\&printf 'build-cpm-repo: wrote %s packages to %s\\n' "$PACKAGE_COUNT" "$REPO"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/build-disk-image.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Build a UEFI-bootable raw disk image from the Core7 installer payloads.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&PARTITIONER=${PARTITIONER:-"$OS_ROOT/build/obj/core7part/core7part"}
\&CORE7BIOS=${CORE7BIOS:-"$OS_ROOT/build/obj/core7bios/core7bios"}
\&ROOTFS_IMAGE=${ROOTFS_IMAGE:-"$OS_ROOT/build/core7-rootfs.ext4"}
\&ESP_IMAGE=${ESP_IMAGE:-"$OS_ROOT/build/core7-esp.fat"}
\&BIOS_BOOT_IMAGE=${BIOS_BOOT_IMAGE:-"$OS_ROOT/build/core7-bios-boot.img"}
\&BIOS_CORE_IMAGE=${BIOS_CORE_IMAGE:-"$OS_ROOT/build/core7-bios-core.img"}
\&OUT=${1:-"$OS_ROOT/build/core7-uefi.img"}
\&DISK_SIZE_MB=${CORE7_DISK_SIZE_MB:-2048}
\&SYS_SIZE_MB=${CORE7_SYS_SIZE_MB:-${CORE7_ROOTFS_SIZE_MB:-768}}
\&LAYOUT=$(mktemp "${TMPDIR:-/tmp}/core7-layout.XXXXXX")
\&TEMP="$OUT.tmp.$$"
\&trap 'rm -f "$LAYOUT" "$TEMP"' EXIT HUP INT TERM
\&
\&for file in "$PARTITIONER" "$CORE7BIOS" "$ROOTFS_IMAGE" "$ESP_IMAGE" \\
\&    "$BIOS_BOOT_IMAGE" "$BIOS_CORE_IMAGE"; do
\&	[ -f "$file" ] || {
\&		printf 'build-disk-image: missing %s\\n' "$file" >&2
\&		exit 1
\&	}
\&done
\&
\&mkdir -p "$(dirname -- "$OUT")"
\&truncate -s "${DISK_SIZE_MB}M" "$TEMP"
\&"$PARTITIONER" --create-standard --esp-size 512 \\
\&	--core7-sys-size "$SYS_SIZE_MB" --quiet "$TEMP" >"$LAYOUT"
\&esp_start=$(sed -n 's/^CORE7_PART1_START=//p' "$LAYOUT")
\&bios_start=$(sed -n 's/^CORE7_PART2_START=//p' "$LAYOUT")
\&root_start=$(sed -n 's/^CORE7_PART3_START=//p' "$LAYOUT")
\&[ -n "$esp_start" ] && [ -n "$bios_start" ] && [ -n "$root_start" ] || {
\&	printf 'build-disk-image: partitioner did not report start sectors\\n' >&2
\&	exit 1
\&}
\&
\&dd if="$ESP_IMAGE" of="$TEMP" bs=512 seek="$esp_start" \\
\&	conv=notrunc status=none
\&dd if="$ROOTFS_IMAGE" of="$TEMP" bs=512 seek="$root_start" \\
\&	conv=notrunc status=none
\&"$CORE7BIOS" "$TEMP" "$bios_start" "$BIOS_BOOT_IMAGE" "$BIOS_CORE_IMAGE" \\
\&	2048 >/dev/null
\&mv -f "$TEMP" "$OUT"
\&printf 'build-disk-image: wrote %s (%s MiB, hybrid BIOS/UEFI GPT)\\n' \\
\&	"$OUT" "$DISK_SIZE_MB"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/build-esp-image.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Build the FAT32 EFI System Partition payload for an installed Core7 disk.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&KERNEL=${KERNEL:-"$OS_ROOT/boot/vmlinuz"}
\&INITRAMFS=${INITRAMFS:-"$OS_ROOT/build/initramfs.img.gz"}
\&OUT=${1:-"$OS_ROOT/build/core7-esp.fat"}
\&SIZE_MB=${CORE7_ESP_SIZE_MB:-128}
\&STAGE=$(mktemp -d "${TMPDIR:-/tmp}/core7-esp.XXXXXX")
\&EFI="$STAGE/BOOTX64.EFI"
\&GRUB_CFG="$OS_ROOT/scripts/core7-grub.cfg"
\&GRUB_BOOTSTRAP="$OS_ROOT/scripts/core7-grub-bootstrap.cfg"
\&TEMP="$OUT.tmp.$$"
\&trap 'rm -rf "$STAGE" "$TEMP"' EXIT HUP INT TERM
\&
\&for file in "$KERNEL" "$INITRAMFS" "$GRUB_CFG" "$GRUB_BOOTSTRAP"; do
\&	[ -f "$file" ] || {
\&		printf 'build-esp-image: missing %s\\n' "$file" >&2
\&		exit 1
\&	}
\&done
\&for command in grub-mkstandalone mkfs.fat mmd mcopy; do
\&	command -v "$command" >/dev/null 2>&1 || {
\&		printf 'build-esp-image: required command not found: %s\\n' "$command" >&2
\&		exit 1
\&	}
\&done
\&
\&mkdir -p "$STAGE/boot" "$(dirname -- "$OUT")"
\&install -m 0644 "$KERNEL" "$STAGE/vmlinuz"
\&install -m 0644 "$INITRAMFS" "$STAGE/core7.initrd"
\&
\&install -m 0644 "$GRUB_CFG" "$STAGE/grub.cfg"
\&
\&# The EFI loader is a tiny bootstrap that finds the ESP and hands control
\&# to the editable /grub.cfg on the FAT filesystem.  The BIOS core image
\&# embeds the same bootstrap, so both firmware paths share one config.
\&grub-mkstandalone -O x86_64-efi -o "$EFI" \\
\&	--modules="part_gpt fat ext2 search search_label linux normal configfile" \\
\&	"boot/grub/grub.cfg=$GRUB_BOOTSTRAP" >/dev/null
\&
\&truncate -s "${SIZE_MB}M" "$TEMP"
\&mkfs.fat -F 32 -n CORE7_EFI "$TEMP" >/dev/null
\&mmd -i "$TEMP" ::/EFI ::/EFI/BOOT
\&mcopy -i "$TEMP" "$EFI" ::/EFI/BOOT/BOOTX64.EFI
\&mcopy -i "$TEMP" "$STAGE/grub.cfg" ::/grub.cfg
\&mcopy -i "$TEMP" "$STAGE/vmlinuz" ::/vmlinuz
\&mcopy -i "$TEMP" "$STAGE/core7.initrd" ::/core7.initrd
\&mv -f "$TEMP" "$OUT"
\&printf 'build-esp-image: wrote %s (%s MiB, label CORE7_EFI)\\n' \\
\&	"$OUT" "$SIZE_MB"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/build-glib.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Build GLib, GObject, GIO, GModule and GThread for the Core7 target.
\&set -eu
\&
\&prog=${0##*/}
\&die() { printf '%s: %s\\n' "$prog" "$*" >&2; exit 1; }
\&
\&self=$0
\&while [ -L "$self" ]; do
\&	link=$(readlink -- "$self")
\&	case $link in
\&	/*) self=$link ;;
\&	*) self=$(dirname -- "$self")/$link ;;
\&	esac
\&done
\&root=$(cd -- "$(dirname -- "$self")/.." && pwd)
\&sysroot=${CORE7_SYSROOT:-$root/toolchain/x86_64-linux-musl}
\&archive=${CORE7_GLIB_ARCHIVE:-$root/dist/glib-2.90.2.tar.xz}
\&source_dir=${CORE7_GLIB_SOURCE:-$root/build/glib-2.90.2}
\&meson_source=${CORE7_MESON_SOURCE:-$root/build/meson-1.6.0}
\&build_dir=${CORE7_GLIB_BUILD:-$root/build/core7-glib}
\&
\&expected_sha=edf473b4f5ee70a31d2410622ee605dc4a2c8c46dbc0ec53c9abbaf3960232fd
\&[ -f "$archive" ] || die "GLib archive not found: $archive"
\&actual_sha=$(sha256sum "$archive" | awk '{print $1}')
\&[ "$actual_sha" = "$expected_sha" ] || die 'GLib archive SHA256 mismatch'
\&[ -f "$meson_source/meson.py" ] || die "Meson source not found: $meson_source"
\&[ -f "$sysroot/lib/pkgconfig/libffi.pc" ] || die 'target libffi is missing'
\&[ -f "$sysroot/lib/pkgconfig/libpcre2-8.pc" ] || die 'target PCRE2 is missing'
\&[ -f "$sysroot/lib/pkgconfig/zlib.pc" ] || die 'target zlib is missing'
\&command -v python3 >/dev/null 2>&1 || die 'python3 is required for Meson'
\&command -v pkg-config >/dev/null 2>&1 || die 'pkg-config is required'
\&
\&if [ ! -f "$source_dir/meson.build" ]; then
\&	mkdir -p "$(dirname -- "$source_dir")"
\&	tar -C "$(dirname -- "$source_dir")" -xf "$archive"
\&fi
\&[ -f "$source_dir/meson.build" ] || die "GLib source not found: $source_dir"
\&
\&rm -rf "$build_dir"
\&mkdir -p "$build_dir"
\&cross_file="$build_dir/core7-cross.ini"
\&{
\&	printf '%s\\n' '[binaries]'
\&	printf "c = '%s'\\n" "$root/toolchain/scripts/core7-cc"
\&	printf "cpp = '%s'\\n" "$root/toolchain/scripts/core7-c++"
\&	printf "ar = '%s'\\n" "$root/toolchain/scripts/core7-ar"
\&	printf "strip = '%s'\\n" "$root/toolchain/scripts/core7-strip"
\&	printf '%s\\n' "pkg-config = 'pkg-config'" '' '[properties]'
\&	printf "sys_root = '%s'\\n" "$sysroot"
\&	printf '%s\\n' 'needs_exe_wrapper = true' '' '[host_machine]'
\&	printf '%s\\n' "system = 'linux'" "cpu_family = 'x86_64'" "cpu = 'x86_64'" "endian = 'little'"
\&} >"$cross_file"
\&
\&export PKG_CONFIG_SYSROOT_DIR="$sysroot"
\&export PKG_CONFIG_PATH="$sysroot/lib/pkgconfig:/usr/lib/pkgconfig:/usr/lib64/pkgconfig:/usr/share/pkgconfig"
\&unset PKG_CONFIG_LIBDIR
\&
\&python3 "$meson_source/meson.py" setup "$build_dir" "$source_dir" \\
\&	--cross-file "$cross_file" \\
\&	--prefix=/ --libdir=lib --includedir=include --datadir=share \\
\&	-Ddefault_library=shared \\
\&	-Dtests=false \\
\&	-Dinstalled_tests=false \\
\&	-Ddocumentation=false \\
\&	-Dman-pages=disabled \\
\&	-Dnls=disabled \\
\&	-Dintrospection=disabled \\
\&	-Dlibmount=disabled \\
\&	-Dselinux=disabled \\
\&	-Dxattr=false \\
\&	-Dlibelf=disabled \\
\&	-Ddtrace=disabled \\
\&	-Dsystemtap=disabled \\
\&	-Dsysprof=disabled \\
\&	-Dbsymbolic_functions=false
\&python3 "$meson_source/meson.py" compile -C "$build_dir"
\&DESTDIR="$sysroot" python3 "$meson_source/meson.py" install -C "$build_dir"
\&printf '%s\\n' 'Core7 GLib stack installed into the target sysroot.'

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/build-gui-stack.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Build the Core7 Wayland/Mesa GUI stack into the target musl sysroot.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&SYSROOT=${CORE7_SYSROOT:-"$OS_ROOT/toolchain/x86_64-linux-musl"}
\&SRC_ROOT="$OS_ROOT/build/gui-src"
\&BUILD_ROOT="$OS_ROOT/build/gui-build"
\&MESON="$OS_ROOT/build/meson-1.6.0/meson.py"
\&JOBS=${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)}
\&
\&CC="$OS_ROOT/toolchain/scripts/core7-cc"
\&CXX="$OS_ROOT/toolchain/scripts/core7-c++"
\&AR="$OS_ROOT/toolchain/scripts/core7-ar"
\&RANLIB="$OS_ROOT/toolchain/scripts/core7-ranlib"
\&STRIP="$OS_ROOT/toolchain/scripts/core7-strip"
\&
\&export PYTHONPATH="$OS_ROOT/build/pydeps${PYTHONPATH:+:$PYTHONPATH}"
\&export PKG_CONFIG_SYSROOT_DIR="$SYSROOT"
\&export PKG_CONFIG_PATH="$SYSROOT/lib/pkgconfig:$SYSROOT/share/pkgconfig:/usr/lib/pkgconfig:/usr/lib64/pkgconfig:/usr/share/pkgconfig"
\&unset PKG_CONFIG_LIBDIR
\&
\&CROSS_FILE="$BUILD_ROOT/core7-cross.txt"
\&LINUX_UAPI="$OS_ROOT/build/linux/6.6.21/usr/include"
\&mkdir -p "$BUILD_ROOT" "$SYSROOT/lib/pkgconfig" "$SYSROOT/include" "$SYSROOT/bin" "$SYSROOT/sbin"
\&
\&{
\&	printf '[binaries]\\n'
\&	printf "c = '%s'\\n" "$CC"
\&	printf "cpp = '%s'\\n" "$CXX"
\&	printf "ar = '%s'\\n" "$AR"
\&	printf "strip = '%s'\\n" "$STRIP"
\&	printf "pkg-config = 'pkg-config'\\n"
\&	printf "wayland-scanner = '%s'\\n\\n" "$(command -v wayland-scanner)"
\&	printf '[built-in options]\\n'
\&	printf "c_args = ['-I%s', '-Wno-sign-compare']\\n" "$LINUX_UAPI"
\&	printf "cpp_args = ['-I%s']\\n\\n" "$LINUX_UAPI"
\&	printf '[properties]\\n'
\&	printf "sys_root = '%s'\\n" "$SYSROOT"
\&	printf "needs_exe_wrapper = true\\n\\n"
\&	printf '[host_machine]\\n'
\&	printf "system = 'linux'\\ncpu_family = 'x86_64'\\ncpu = 'x86_64'\\nendian = 'little'\\n"
\&} >"$CROSS_FILE"
\&
\&meson_build() {
\&	name=$1
\&	srcdir=$2
\&	shift 2
\&	bdir="$BUILD_ROOT/$name"
\&	[ -f "$bdir/.installed" ] && return 0
\&	rm -rf "$bdir"
\&	python3 "$MESON" setup "$bdir" "$srcdir" \\
\&		--cross-file "$CROSS_FILE" \\
\&		--prefix=/ --libdir=lib --includedir=include --datadir=share \\
\&		-Ddefault_library=shared \\
\&		-Dwerror=false \\
\&		"$@"
\&	python3 "$MESON" compile -C "$bdir" -j"$JOBS"
\&	DESTDIR="$SYSROOT" python3 "$MESON" install -C "$bdir"
\&	touch "$bdir/.installed"
\&}
\&
\&# 1. expat
\&if [ ! -f "$BUILD_ROOT/expat/.installed" ]; then
\&	rm -rf "$BUILD_ROOT/expat" && mkdir -p "$BUILD_ROOT/expat"
\&	(
\&		cd "$BUILD_ROOT/expat"
\&		CC="$CC" AR="$AR" RANLIB="$RANLIB" CFLAGS="-O2 -I$LINUX_UAPI" \\
\&			"$SRC_ROOT/expat-2.6.4/configure" \\
\&			--host=x86_64-linux-musl --prefix=/ --libdir=/lib \\
\&			--enable-shared --disable-static --without-docbook --without-examples --without-tests
\&		make -j"$JOBS"
\&		make install DESTDIR="$SYSROOT"
\&	)
\&	touch "$BUILD_ROOT/expat/.installed"
\&fi
\&
\&# 2. libudev-zero
\&if [ ! -f "$BUILD_ROOT/libudev-zero/.installed" ]; then
\&	mkdir -p "$BUILD_ROOT/libudev-zero"
\&	make -C "$SRC_ROOT/libudev-zero-1.0.3" clean >/dev/null 2>&1 || true
\&	make -C "$SRC_ROOT/libudev-zero-1.0.3" -j"$JOBS" \\
\&		CC="$CC" AR="$AR" CFLAGS="-O2 -fPIC -I$LINUX_UAPI" PREFIX=/ LIBDIR=/lib INCLUDEDIR=/include
\&	make -C "$SRC_ROOT/libudev-zero-1.0.3" \\
\&		PREFIX=/ LIBDIR=/lib INCLUDEDIR=/include DESTDIR="$SYSROOT" install
\&	touch "$BUILD_ROOT/libudev-zero/.installed"
\&fi
\&
\&# 2b. libpciaccess
\&meson_build libpciaccess "$SRC_ROOT/libpciaccess-0.18.1"
\&
\&# 3. libdrm
\&meson_build libdrm "$SRC_ROOT/libdrm-2.4.124" \\
\&	-Dintel=enabled -Damdgpu=enabled -Dnouveau=enabled -Dradeon=enabled \\
\&	-Dvmwgfx=disabled -Detnaviv=disabled -Dexynos=disabled -Dfreedreno=disabled \\
\&	-Dtegra=disabled -Domap=disabled -Dvc4=disabled -Dcairo-tests=disabled \\
\&	-Dman-pages=disabled -Dtests=false -Dudev=true
\&
\&# 4. pixman
\&meson_build pixman "$SRC_ROOT/pixman-0.44.2" \\
\&	-Dtests=disabled -Ddemos=disabled -Dgtk=disabled
\&
\&# 5. wayland-protocols
\&meson_build wayland-protocols "$SRC_ROOT/wayland-protocols-1.38" \\
\&	-Dtests=false
\&
\&# 6. libxkbcommon
\&meson_build libxkbcommon "$SRC_ROOT/libxkbcommon-1.7.0" \\
\&	-Denable-x11=false -Denable-docs=false -Denable-wayland=true \\
\&	-Denable-xkbregistry=false -Denable-bash-completion=false
\&
\&# 7. seatd
\&meson_build seatd "$SRC_ROOT/seatd-0.9.1" \\
\&	-Dlibseat-builtin=enabled -Dserver=enabled -Dexamples=disabled -Dman-pages=disabled
\&
\&# 8. libevdev
\&meson_build libevdev "$SRC_ROOT/libevdev-1.13.3" \\
\&	-Dtests=disabled -Ddocumentation=disabled
\&
\&# 9. mtdev
\&if [ ! -f "$BUILD_ROOT/mtdev/.installed" ]; then
\&	rm -rf "$BUILD_ROOT/mtdev" && mkdir -p "$BUILD_ROOT/mtdev"
\&	(
\&		cd "$BUILD_ROOT/mtdev"
\&		CC="$CC" AR="$AR" RANLIB="$RANLIB" CFLAGS="-O2 -I$LINUX_UAPI" \\
\&			"$SRC_ROOT/mtdev-1.1.7/configure" \\
\&			--host=x86_64-linux-musl --prefix=/ --libdir=/lib \\
\&			--enable-shared --disable-static
\&		make -j"$JOBS"
\&		make install DESTDIR="$SYSROOT"
\&	)
\&	touch "$BUILD_ROOT/mtdev/.installed"
\&fi
\&
\&# 10. libinput
\&meson_build libinput "$SRC_ROOT/libinput-1.27.0" \\
\&	-Dlibwacom=false -Ddebug-gui=false -Dtests=false -Ddocumentation=false \\
\&	-Dzshcompletiondir=no
\&
\&# 11. Mesa (Gallium swrast/virgl/iris/crocus/nouveau, EGL/GLES2/GBM, Wayland+DRM)
\&meson_build mesa "$SRC_ROOT/mesa-24.3.1" \\
\&	-Dplatforms=wayland \\
\&	-Dgallium-drivers=softpipe,virgl,crocus,nouveau \\
\&	-Dvulkan-drivers= \\
\&	-Dllvm=disabled \\
\&	-Dglvnd=disabled \\
\&	-Dglx=disabled \\
\&	-Degl=enabled \\
\&	-Dgbm=enabled \\
\&	-Dgles1=disabled \\
\&	-Dgles2=enabled \\
\&	-Dshared-glapi=enabled \\
\&	-Dopengl=true \\
\&	-Dxmlconfig=disabled \\
\&	-Dzstd=disabled \\
\&	-Dvalgrind=disabled \\
\&	-Dtools=
\&
\&# 11b. libdisplay-info
\&meson_build libdisplay-info "$SRC_ROOT/libdisplay-info-0.2.0"
\&
\&# 12. wlroots
\&meson_build wlroots "$SRC_ROOT/wlroots-0.18.2" \\
\&	-Dxwayland=disabled \\
\&	-Dexamples=false \\
\&	-Dbackends=drm,libinput \\
\&	-Drenderers=gles2 \\
\&	-Dallocators=gbm
\&
\&# 13. tinywl compositor (from wlroots)
\&if [ ! -f "$SYSROOT/bin/tinywl" ]; then
\&	mkdir -p "$BUILD_ROOT/tinywl"
\&	wayland-scanner server-header \\
\&		"$SYSROOT/share/wayland-protocols/stable/xdg-shell/xdg-shell.xml" \\
\&		"$BUILD_ROOT/tinywl/xdg-shell-protocol.h"
\&	"$CC" -O2 -DWLR_USE_UNSTABLE \\
\&		-I"$BUILD_ROOT/tinywl" -I"$SYSROOT/include" -I"$SYSROOT/include/pixman-1" \\
\&		-I"$SYSROOT/include/wlroots-0.18" -I"$SYSROOT/include/libdrm" \\
\&		"$SRC_ROOT/wlroots-0.18.2/tinywl/tinywl.c" \\
\&		-o "$SYSROOT/bin/tinywl" \\
\&		-L"$SYSROOT/lib" -lwlroots-0.18 -lwayland-server -lxkbcommon -lpixman-1 -linput -ldrm -lEGL -lGLESv2 -lgbm -lseat -ludev
\&fi
\&
\&printf 'build-gui-stack: Mesa + wlroots + tinywl built successfully!\\n'

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/build-iso.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Build a hybrid BIOS/UEFI bootable Core7 installer ISO.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&INITRAMFS=${INITRAMFS:-"$OS_ROOT/build/initramfs.img.gz"}
\&KERNEL=${KERNEL:-"$OS_ROOT/boot/vmlinuz"}
\&PAYLOAD_ROOT=${PAYLOAD_ROOT:-"$OS_ROOT/rootfs/packages"}
\&OUT=${1:-"$OS_ROOT/build/core7-installer.iso"}
\&STAGE=$(mktemp -d "${TMPDIR:-/tmp}/core7-iso.XXXXXX")
\&trap 'rm -rf "$STAGE"' EXIT HUP INT TERM
\&
\&need_file()
\&{
\&	[ -f "$1" ] || {
\&		printf 'build-iso: missing %s\\n' "$1" >&2
\&		exit 1
\&	}
\&}
\&
\&need_command()
\&{
\&	command -v "$1" >/dev/null 2>&1 || {
\&		printf 'build-iso: required command not found: %s\\n' "$1" >&2
\&		exit 1
\&	}
\&}
\&
\&need_file "$KERNEL"
\&need_file "$INITRAMFS"
\&need_file "$PAYLOAD_ROOT/core7-rootfs.ext4"
\&need_file "$PAYLOAD_ROOT/core7-esp.fat"
\&need_file "$PAYLOAD_ROOT/core7-bios-boot.img"
\&need_file "$PAYLOAD_ROOT/core7-bios-core.img"
\&need_command grub-mkrescue
\&need_command xorriso
\&
\&mkdir -p "$STAGE/boot/grub" "$STAGE/packages" "$(dirname -- "$OUT")"
\&install -m 0644 "$KERNEL" "$STAGE/boot/vmlinuz"
\&install -m 0644 "$INITRAMFS" "$STAGE/boot/core7.initrd"
\&install -m 0644 "$PAYLOAD_ROOT/core7-rootfs.ext4" "$STAGE/packages/core7-rootfs.ext4"
\&install -m 0644 "$PAYLOAD_ROOT/core7-esp.fat" "$STAGE/packages/core7-esp.fat"
\&install -m 0644 "$PAYLOAD_ROOT/core7-bios-boot.img" \\
\&	"$STAGE/packages/core7-bios-boot.img"
\&install -m 0644 "$PAYLOAD_ROOT/core7-bios-core.img" \\
\&	"$STAGE/packages/core7-bios-core.img"
\&
\&# Keep the .cpm packages on the ISO so the live "(U)pgrade packages" path
\&# uses the same payload directory as the disk installer.
\&for package in "$PAYLOAD_ROOT"/*.cpm; do
\&	[ -f "$package" ] || continue
\&	install -m 0644 "$package" "$STAGE/packages/"
\&done
\&
\&cat >"$STAGE/boot/grub/grub.cfg" <<'EOF'
\&set timeout=5
\&set default=0
\&
\&menuentry "Core7 installer (UEFI/BIOS)" {
\&    linux /boot/vmlinuz console=tty0 console=ttyS0,115200 rdinit=/init core7.install=1
\&    initrd /boot/core7.initrd
\&}
\&
\&menuentry "Core7 rescue shell" {
\&    linux /boot/vmlinuz console=tty0 console=ttyS0,115200 rdinit=/init
\&    initrd /boot/core7.initrd
\&}
\&EOF
\&
\&grub-mkrescue -o "$OUT" "$STAGE" >/dev/null
\&printf 'build-iso: wrote %s\\n' "$OUT"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/build-libffi.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Build the target libffi prerequisite for Wayland and GLib.
\&set -eu
\&
\&prog=${0##*/}
\&die() { printf '%s: %s\\n' "$prog" "$*" >&2; exit 1; }
\&
\&self=$0
\&while [ -L "$self" ]; do
\&	link=$(readlink -- "$self")
\&	case $link in
\&	/*) self=$link ;;
\&	*) self=$(dirname -- "$self")/$link ;;
\&	esac
\&done
\&root=$(cd -- "$(dirname -- "$self")/.." && pwd)
\&archive=${CORE7_LIBFFI_ARCHIVE:-$root/dist/libffi-3.4.6.tar.gz}
\&source_dir=${CORE7_LIBFFI_SOURCE:-$root/build/libffi-3.4.6}
\&prefix=${CORE7_LIBFFI_PREFIX:-$root/build/libffi-prefix}
\&
\&expected_sha=b0dea9df23c863a7a50e825440f3ebffabd65df1497108e5d437747843895a4e
\&[ -f "$archive" ] || die "libffi archive not found: $archive"
\&actual_sha=$(sha256sum "$archive" | awk '{print $1}')
\&[ "$actual_sha" = "$expected_sha" ] || die 'libffi archive SHA256 mismatch'
\&
\&[ -x "$root/toolchain/scripts/core7-cc" ] || die 'Core7 C compiler wrapper is missing'
\&[ -x "$root/toolchain/scripts/core7-ar" ] || die 'Core7 archiver wrapper is missing'
\&[ -x "$root/toolchain/scripts/core7-ranlib" ] || die 'Core7 ranlib wrapper is missing'
\&command -v make >/dev/null 2>&1 || die 'make is required'
\&
\&rm -rf "$source_dir" "$prefix"
\&mkdir -p "$(dirname -- "$source_dir")"
\&tar -C "$(dirname -- "$source_dir")" -xf "$archive"
\&
\&cd "$source_dir"
\&CC="$root/toolchain/scripts/core7-cc" \\
\&AR="$root/toolchain/scripts/core7-ar" \\
\&RANLIB="$root/toolchain/scripts/core7-ranlib" \\
\&CFLAGS='-O2 -fPIC -idirafter /usr/include -idirafter /usr/include/x86_64-linux-gnu' \\
\&./configure --host=x86_64-linux-musl --prefix="$prefix" \\
\&	--enable-static --disable-shared --disable-docs
\&make
\&make install
\&printf '%s\\n' 'Core7 libffi installed into the build prefix.'

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/build-linux.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Build the Core7 kernel and install its modules into the target rootfs.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&LINUX_VERSION=${LINUX_VERSION:-6.6.21}
\&SRC=${LINUX_SRC:-"$OS_ROOT/vendor/linux/$LINUX_VERSION"}
\&BUILD=${LINUX_BUILD:-"$OS_ROOT/build/linux/$LINUX_VERSION"}
\&CONFIG=${CORE7_KERNEL_CONFIG:-"$OS_ROOT/kernel/configs/x86_64-hardware.config"}
\&ROOTFS=${ROOTFS:-"$OS_ROOT/rootfs"}
\&KERNEL_OUT=${KERNEL_OUT:-"$OS_ROOT/boot/vmlinuz"}
\&KERNEL_CC=${KERNEL_CC:-gcc}
\&JOBS=${JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)}
\&HOST_PKGCONFIG=
\&LIBELF_STAGE="$OS_ROOT/build/host/elfutils"
\&
\&if [ -n "${CORE7_LIBELF_INCLUDE:-}" ]; then
\&	HOST_PKGCONFIG="$OS_ROOT/scripts/host-pkg-config"
\&elif [ -f "$LIBELF_STAGE/usr/include/libelf.h" ]; then
\&	CORE7_LIBELF_INCLUDE="$LIBELF_STAGE/usr/include"
\&	CORE7_LIBELF_LIBDIR="$LIBELF_STAGE/usr/lib"
\&	CORE7_LIBELF_LIBS="-L$LIBELF_STAGE/usr/lib -lelf -l:libzstd.so.1 -l:libz.so.1"
\&	HOST_PKGCONFIG="$OS_ROOT/scripts/host-pkg-config"
\&	export CORE7_LIBELF_INCLUDE CORE7_LIBELF_LIBDIR CORE7_LIBELF_LIBS
\&fi
\&
\&# objtool is required by RETHUNK/ORC/IBT on x86_64 and links against libelf.
\&if [ -z "$HOST_PKGCONFIG" ] && [ ! -f /usr/include/libelf.h ] && \\
\&    [ ! -f /usr/local/include/libelf.h ]; then
\&	printf 'build-linux: host libelf development headers not found\\n' >&2
\&	printf 'build-linux: install elfutils-devel, or set CORE7_LIBELF_INCLUDE,\\n' >&2
\&	printf 'build-linux: CORE7_LIBELF_LIBDIR and CORE7_LIBELF_LIBS\\n' >&2
\&	exit 1
\&fi
\&
\&MAKE_ENV=
\&if [ -n "$HOST_PKGCONFIG" ]; then
\&	MAKE_ENV="HOSTPKG_CONFIG=$HOST_PKGCONFIG"
\&fi
\&
\&[ -f "$SRC/Makefile" ] || {
\&	printf 'build-linux: missing source (run scripts/sync-linux.sh)\\n' >&2
\&	exit 1
\&}
\&[ -f "$CONFIG" ] || {
\&	printf 'build-linux: missing config: %s\\n' "$CONFIG" >&2
\&	exit 1
\&}
\&command -v "$KERNEL_CC" >/dev/null 2>&1 || {
\&	printf 'build-linux: host compiler not found: %s\\n' "$KERNEL_CC" >&2
\&	exit 1
\&}
\&
\&mkdir -p "$BUILD" "$(dirname -- "$KERNEL_OUT")" "$ROOTFS/lib/modules"
\&if ! cmp -s "$CONFIG" "$BUILD/.config"; then
\&	cp "$CONFIG" "$BUILD/.config"
\&	make -s -C "$SRC" O="$BUILD" CC="$KERNEL_CC" olddefconfig
\&fi
\&
\&make -C "$SRC" O="$BUILD" CC="$KERNEL_CC" $MAKE_ENV -j"$JOBS" bzImage modules
\&
\&KREL=$LINUX_VERSION
\&if [ -f "$BUILD/include/config/kernel.release" ]; then
\&	KREL=$(cat "$BUILD/include/config/kernel.release")
\&fi
\&rm -rf "$ROOTFS/lib/modules/$KREL"
\&make -C "$SRC" O="$BUILD" CC="$KERNEL_CC" $MAKE_ENV INSTALL_MOD_PATH="$ROOTFS" \\
\&	INSTALL_MOD_STRIP=1 modules_install
\&# The build/source links point into the host build tree and are useless on
\&# the target.
\&rm -f "$ROOTFS/lib/modules/$KREL/build" "$ROOTFS/lib/modules/$KREL/source"
\&install -m 0644 "$BUILD/arch/x86/boot/bzImage" "$KERNEL_OUT"
\&
\&if command -v depmod >/dev/null 2>&1; then
\&	depmod -b "$ROOTFS" "$KREL"
\&else
\&	printf 'build-linux: warning: host depmod not found; modules.dep is stale\\n' >&2
\&fi
\&
\&printf 'build-linux: installed %s and modules in %s/lib/modules/%s\\n' \\
\&	"$KERNEL_OUT" "$ROOTFS" "$KREL"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/build-pcre2.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Build PCRE2 8-bit Unicode support for the Core7 target sysroot.
\&set -eu
\&
\&prog=${0##*/}
\&die() { printf '%s: %s\\n' "$prog" "$*" >&2; exit 1; }
\&
\&self=$0
\&while [ -L "$self" ]; do
\&	link=$(readlink -- "$self")
\&	case $link in
\&	/*) self=$link ;;
\&	*) self=$(dirname -- "$self")/$link ;;
\&	esac
\&done
\&root=$(cd -- "$(dirname -- "$self")/.." && pwd)
\&sysroot=${CORE7_SYSROOT:-$root/toolchain/x86_64-linux-musl}
\&archive=${CORE7_PCRE2_ARCHIVE:-$root/dist/pcre2-10.49.tar.bz2}
\&source_dir=${CORE7_PCRE2_SOURCE:-$root/build/pcre2-10.49}
\&build_dir=${CORE7_PCRE2_BUILD:-$root/build/core7-pcre2}
\&
\&expected_sha=53c156e1ba416a20da8e65395daa132da0d80e76910424caca3fcdae7831d384
\&[ -f "$archive" ] || die "PCRE2 archive not found: $archive"
\&actual_sha=$(sha256sum "$archive" | awk '{print $1}')
\&[ "$actual_sha" = "$expected_sha" ] || die 'PCRE2 archive SHA256 mismatch'
\&[ -x "$root/toolchain/scripts/core7-cc" ] || die 'Core7 C compiler wrapper is missing'
\&command -v cmake >/dev/null 2>&1 || die 'cmake is required'
\&command -v ninja >/dev/null 2>&1 || die 'ninja is required'
\&
\&if [ ! -f "$source_dir/CMakeLists.txt" ]; then
\&	mkdir -p "$(dirname -- "$source_dir")"
\&	tar -C "$(dirname -- "$source_dir")" -xf "$archive"
\&fi
\&[ -f "$source_dir/CMakeLists.txt" ] || die "PCRE2 source not found: $source_dir"
\&
\&toolchain_file=$(mktemp "${TMPDIR:-/tmp}/core7-pcre2-toolchain.XXXXXX")
\&trap 'rm -f "$toolchain_file"' EXIT INT TERM
\&{
\&	printf '%s\\n' 'set(CMAKE_SYSTEM_NAME Linux)' 'set(CMAKE_SYSTEM_PROCESSOR x86_64)'
\&	printf 'set(CMAKE_C_COMPILER "%s")\\n' "$root/toolchain/scripts/core7-cc"
\&	printf 'set(CMAKE_AR "%s")\\n' "$root/toolchain/scripts/core7-ar"
\&	printf 'set(CMAKE_RANLIB "%s")\\n' "$root/toolchain/scripts/core7-ranlib"
\&	printf 'set(CMAKE_STRIP "%s")\\n' "$root/toolchain/scripts/core7-strip"
\&	printf 'set(CMAKE_SYSROOT "%s")\\n' "$sysroot"
\&	printf '%s\\n' 'set(CMAKE_C_COMPILER_TARGET x86_64-linux-musl)' \\
\&		'set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)'
\&} >"$toolchain_file"
\&
\&rm -rf "$build_dir"
\&cmake -G Ninja -S "$source_dir" -B "$build_dir" \\
\&	-DCMAKE_TOOLCHAIN_FILE="$toolchain_file" \\
\&	-DCMAKE_INSTALL_PREFIX=/usr \\
\&	-DCMAKE_INSTALL_LIBDIR=lib \\
\&	-DCMAKE_INSTALL_INCLUDEDIR=include \\
\&	-DCMAKE_BUILD_TYPE=Release \\
\&	-DBUILD_SHARED_LIBS=ON \\
\&	-DBUILD_STATIC_LIBS=ON \\
\&	-DPCRE2_STATIC_PIC=ON \\
\&	-DPCRE2_BUILD_PCRE2_8=ON \\
\&	-DPCRE2_BUILD_PCRE2_16=OFF \\
\&	-DPCRE2_BUILD_PCRE2_32=OFF \\
\&	-DPCRE2_BUILD_PCRE2GREP=OFF \\
\&	-DPCRE2_BUILD_TESTS=OFF \\
\&	-DPCRE2_SUPPORT_JIT=OFF \\
\&	-DPCRE2_SUPPORT_UNICODE=ON \\
\&	-DCMAKE_DISABLE_FIND_PACKAGE_ZLIB=TRUE \\
\&	-DCMAKE_DISABLE_FIND_PACKAGE_BZip2=TRUE
\&cmake --build "$build_dir"
\&
\&stage=$(mktemp -d "${TMPDIR:-/tmp}/core7-pcre2-stage.XXXXXX")
\&trap 'rm -f "$toolchain_file"; rm -rf "$stage"' EXIT INT TERM
\&DESTDIR="$stage" cmake --install "$build_dir"
\&mkdir -p "$sysroot"
\&for part in bin include lib share; do
\&	[ -d "$stage/usr/$part" ] || continue
\&	mkdir -p "$sysroot/$part"
\&	cp -a "$stage/usr/$part/." "$sysroot/$part/"
\&done
\&for pc in "$sysroot/lib/pkgconfig"/*.pc; do
\&	[ -f "$pc" ] || continue
\&	sed -i 's|^prefix=/usr$|prefix=/|' "$pc"
\&done
\&printf '%s\\n' 'Core7 PCRE2 installed into the target sysroot.'

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/build-wayland.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Build the target Wayland libraries against the Core7 musl sysroot.
\&set -eu
\&
\&prog=${0##*/}
\&die() { printf '%s: %s\\n' "$prog" "$*" >&2; exit 1; }
\&
\&self=$0
\&while [ -L "$self" ]; do
\&	link=$(readlink -- "$self")
\&	case $link in
\&	/*) self=$link ;;
\&	*) self=$(dirname -- "$self")/$link ;;
\&	esac
\&done
\&root=$(cd -- "$(dirname -- "$self")/.." && pwd)
\&sysroot=${CORE7_SYSROOT:-$root/toolchain/x86_64-linux-musl}
\&archive=${CORE7_WAYLAND_ARCHIVE:-$root/dist/wayland-1.26.0.tar.xz}
\&source_dir=${CORE7_WAYLAND_SOURCE:-$root/build/wayland-1.26.0}
\&meson_source=${CORE7_MESON_SOURCE:-$root/build/meson-1.6.0}
\&libffi_prefix=${CORE7_LIBFFI_PREFIX:-$root/build/libffi-prefix}
\&build_dir=${CORE7_WAYLAND_BUILD:-$root/build/core7-wayland}
\&
\&expected_sha=64176eaa46e4969903e286f8e5ef8331affc17fdf03ac9b58381d2b23162b7a3
\&[ -f "$archive" ] || die "Wayland archive not found: $archive"
\&actual_sha=$(sha256sum "$archive" | awk '{print $1}')
\&[ "$actual_sha" = "$expected_sha" ] || die "Wayland archive SHA256 mismatch"
\&
\&command -v python3 >/dev/null 2>&1 || die 'python3 is required for Meson'
\&command -v pkg-config >/dev/null 2>&1 || die 'pkg-config is required'
\&[ -f "$meson_source/meson.py" ] || die "Meson source not found: $meson_source"
\&[ -f "$libffi_prefix/include/ffi.h" ] || die "libffi headers not found: $libffi_prefix"
\&[ -f "$libffi_prefix/lib/libffi.a" ] || die "libffi archive not found: $libffi_prefix"
\&
\&if [ ! -f "$source_dir/meson.build" ]; then
\&	mkdir -p "$(dirname -- "$source_dir")"
\&	tar -C "$(dirname -- "$source_dir")" -xf "$archive"
\&fi
\&[ -f "$source_dir/meson.build" ] || die "Wayland source not found: $source_dir"
\&
\&mkdir -p "$sysroot/include" "$sysroot/lib/pkgconfig"
\&install -m 0644 "$libffi_prefix/include/ffi.h" "$sysroot/include/ffi.h"
\&install -m 0644 "$libffi_prefix/include/ffitarget.h" "$sysroot/include/ffitarget.h"
\&install -m 0644 "$libffi_prefix/lib/libffi.a" "$sysroot/lib/libffi.a"
\&sed 's|^prefix=.*|prefix=/|' "$libffi_prefix/lib/pkgconfig/libffi.pc" \\
\&	>"$sysroot/lib/pkgconfig/libffi.pc"
\&
\&cross_file=$(mktemp "${TMPDIR:-/tmp}/core7-wayland-cross.XXXXXX")
\&trap 'rm -f "$cross_file"' EXIT INT TERM
\&{
\&	printf '%s\\n' '[binaries]'
\&	printf "c = '%s'\\n" "$root/toolchain/scripts/core7-cc"
\&	printf "cpp = '%s'\\n" "$root/toolchain/scripts/core7-c++"
\&	printf "ar = '%s'\\n" "$root/toolchain/scripts/core7-ar"
\&	printf "strip = '%s'\\n" "$root/toolchain/scripts/core7-strip"
\&	printf '%s\\n' "pkg-config = 'pkg-config'" '' '[properties]'
\&	printf "sys_root = '%s'\\n" "$sysroot"
\&	printf '%s\\n' 'needs_exe_wrapper = true' '' '[host_machine]'
\&	printf '%s\\n' "system = 'linux'" "cpu_family = 'x86_64'" "cpu = 'x86_64'" "endian = 'little'"
\&} >"$cross_file"
\&
\&export PKG_CONFIG_SYSROOT_DIR="$sysroot"
\&export PKG_CONFIG_PATH="$sysroot/lib/pkgconfig:/usr/lib/pkgconfig:/usr/lib64/pkgconfig:/usr/share/pkgconfig"
\&unset PKG_CONFIG_LIBDIR
\&
\&rm -rf "$build_dir"
\&python3 "$meson_source/meson.py" setup "$build_dir" "$source_dir" \\
\&	--cross-file "$cross_file" \\
\&	--prefix=/ --libdir=lib --includedir=include --datadir=share \\
\&	-Ddefault_library=shared \\
\&	-Dlibraries=true \\
\&	-Dscanner=false \\
\&	-Dtests=false \\
\&	-Ddocumentation=false \\
\&	-Ddtd_validation=false
\&python3 "$meson_source/meson.py" compile -C "$build_dir"
\&DESTDIR="$sysroot" python3 "$meson_source/meson.py" install -C "$build_dir"
\&printf '%s\\n' 'Core7 Wayland libraries installed into the target sysroot.'

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/build-zlib.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Build zlib for the Core7 target sysroot.
\&set -eu
\&
\&prog=${0##*/}
\&die() { printf '%s: %s\\n' "$prog" "$*" >&2; exit 1; }
\&
\&self=$0
\&while [ -L "$self" ]; do
\&	link=$(readlink -- "$self")
\&	case $link in
\&	/*) self=$link ;;
\&	*) self=$(dirname -- "$self")/$link ;;
\&	esac
\&done
\&root=$(cd -- "$(dirname -- "$self")/.." && pwd)
\&sysroot=${CORE7_SYSROOT:-$root/toolchain/x86_64-linux-musl}
\&archive=${CORE7_ZLIB_ARCHIVE:-$root/dist/zlib-1.4.tar.xz}
\&source_dir=${CORE7_ZLIB_SOURCE:-$root/build/zlib-1.4}
\&stage=${CORE7_ZLIB_STAGE:-$root/build/zlib-stage}
\&
\&expected_sha=4f11c512053d7bab8d9e9b89bde3575add3e4c50a383b42ef6cb837035fc5a7c
\&[ -f "$archive" ] || die "zlib archive not found: $archive"
\&actual_sha=$(sha256sum "$archive" | awk '{print $1}')
\&[ "$actual_sha" = "$expected_sha" ] || die 'zlib archive SHA256 mismatch'
\&[ -x "$root/toolchain/scripts/core7-cc" ] || die 'Core7 C compiler wrapper is missing'
\&command -v make >/dev/null 2>&1 || die 'make is required'
\&
\&rm -rf "$source_dir" "$stage"
\&mkdir -p "$(dirname -- "$source_dir")"
\&tar -C "$(dirname -- "$source_dir")" -xf "$archive"
\&cd "$source_dir"
\&CC="$root/toolchain/scripts/core7-cc" \\
\&AR="$root/toolchain/scripts/core7-ar" \\
\&RANLIB="$root/toolchain/scripts/core7-ranlib" \\
\&CFLAGS='-O2 -fPIC' \\
\&./configure --prefix=/usr --libdir=/usr/lib
\&make
\&make DESTDIR="$stage" install
\&
\&for part in include lib share; do
\&	[ -d "$stage/usr/$part" ] || continue
\&	mkdir -p "$sysroot/$part"
\&	cp -a "$stage/usr/$part/." "$sysroot/$part/"
\&done
\&sed -i 's|^prefix=/usr$|prefix=/|' "$sysroot/lib/pkgconfig/zlib.pc"
\&printf '%s\\n' 'Core7 zlib installed into the target sysroot.'

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/check-desktop-stack.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Compile/link a target smoke program against the staged desktop libraries.
\&set -eu
\&
\&prog=${0##*/}
\&die() { printf '%s: %s\\n' "$prog" "$*" >&2; exit 1; }
\&
\&self=$0
\&while [ -L "$self" ]; do
\&	link=$(readlink -- "$self")
\&	case "$link" in
\&	/*) self=$link ;;
\&	*) self=$(dirname -- "$self")/$link ;;
\&	esac
\&done
\&root=$(cd -- "$(dirname -- "$self")/.." && pwd)
\&sysroot=${CORE7_SYSROOT:-$root/toolchain/x86_64-linux-musl}
\&cc=$root/toolchain/scripts/core7-cc
\&build=${CORE7_DESKTOP_CHECK_BUILD:-$root/build/core7-desktop-check}
\&rootfs=${ROOTFS:-$root/rootfs}
\&
\&[ -x "$cc" ] || die 'Core7 compiler wrapper is missing'
\&[ -f "$sysroot/include/glib-2.0/glib.h" ] || die 'GLib headers are missing'
\&[ -f "$sysroot/include/wayland-client.h" ] || die 'Wayland headers are missing'
\&[ -f "$sysroot/lib/pkgconfig/glib-2.0.pc" ] || die 'GLib pkg-config metadata is missing'
\&[ -f "$sysroot/lib/pkgconfig/wayland-client.pc" ] || die 'Wayland pkg-config metadata is missing'
\&command -v pkg-config >/dev/null 2>&1 || die 'pkg-config is required'
\&command -v readelf >/dev/null 2>&1 || die 'readelf is required'
\&
\&mkdir -p "$build"
\&source="$build/smoke.c"
\&binary="$build/smoke"
\&cat >"$source" <<'EOF'
\&#include <glib.h>
\&#include <wayland-client.h>
\&
\&int main(void) {
\&	GString *message = g_string_new("Core7 desktop stack OK");
\&	struct wl_display *display = wl_display_connect(NULL);
\&	if (display != NULL)
\&		wl_display_disconnect(display);
\&	g_string_free(message, TRUE);
\&	return 0;
\&}
\&EOF
\&
\&export PKG_CONFIG_SYSROOT_DIR="$sysroot"
\&export PKG_CONFIG_PATH="$sysroot/lib/pkgconfig:/usr/lib/pkgconfig:/usr/lib64/pkgconfig:/usr/share/pkgconfig"
\&unset PKG_CONFIG_LIBDIR
\&
\&"$cc" $(pkg-config --cflags glib-2.0 wayland-client) "$source" \\
\&	-o "$binary" $(pkg-config --libs glib-2.0 wayland-client)
\&
\&file "$binary" | grep -q 'x86-64' || die 'smoke binary is not x86_64'
\&readelf -l "$binary" | grep -q '/lib/ld-musl-x86_64.so.1' || \\
\&	die 'smoke binary has the wrong dynamic interpreter'
\&for needed in libglib-2.0.so.0 libwayland-client.so.0 libc.so; do
\&	readelf -d "$binary" | grep -q "Shared library: \\[$needed\\]" || \\
\&		die "smoke binary is missing NEEDED $needed"
\&done
\&
\&[ -L "$rootfs/lib/ld-musl-x86_64.so.1" ] || \\
\&	die 'desktop runtime has not been staged into rootfs'
\&printf '%s\\n' 'Core7 desktop stack target compile/link check passed.'

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/check-kernel-profile.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Validate a kernel image against the Core7 hardware profile.
\&#
\&# When CORE7_KERNEL_CONFIG is unset, the .config is read from the IKCONFIG
\&# blob embedded in the image.  Kernels built without CONFIG_IKCONFIG require
\&# an explicit config path.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&KERNEL=${1:-"$OS_ROOT/boot/vmlinuz"}
\&PROFILE=${CORE7_KERNEL_PROFILE:-"$OS_ROOT/kernel/profiles/x86_64-uefi-generic.fragment"}
\&CONFIG=${CORE7_KERNEL_CONFIG:-}
\&CONFIG_SOURCE=
\&TMP=
\&
\&cleanup()
\&{
\&	[ -n "$TMP" ] && rm -rf "$TMP"
\&}
\&trap cleanup EXIT HUP INT TERM
\&
\&[ -f "$KERNEL" ] || {
\&	printf 'kernel-profile: missing kernel image: %s\\n' "$KERNEL" >&2
\&	exit 1
\&}
\&[ -f "$PROFILE" ] || {
\&	printf 'kernel-profile: missing profile: %s\\n' "$PROFILE" >&2
\&	exit 1
\&}
\&
\&file_output=$(file "$KERNEL")
\&printf '%s\\n' "$file_output" | grep -q 'x86 boot executable.*bzImage' || {
\&	printf 'kernel-profile: not an x86_64 bzImage: %s\\n' "$file_output" >&2
\&	exit 1
\&}
\&strings "$KERNEL" | grep -q 'EFI stub:' || {
\&	printf 'kernel-profile: EFI stub marker missing from %s\\n' "$KERNEL" >&2
\&	exit 1
\&}
\&
\&if [ -z "$CONFIG" ]; then
\&	TMP=$(mktemp -d "${TMPDIR:-/tmp}/core7-kprofile.XXXXXX")
\&	if ! "$OS_ROOT/scripts/extract-ikconfig.sh" "$KERNEL" \\
\&	    > "$TMP/config" 2>"$TMP/error"; then
\&		CONFIG="$OS_ROOT/kernel/configs/x86_64-hardware.config"
\&		[ -f "$CONFIG" ] || {
\&			cat "$TMP/error" >&2
\&			printf 'kernel-profile: set CORE7_KERNEL_CONFIG for a kernel without IKCONFIG\\n' >&2
\&			exit 1
\&		}
\&		CONFIG_SOURCE=checked-in
\&	else
\&		CONFIG="$TMP/config"
\&		CONFIG_SOURCE=embedded
\&	fi
\&fi
\&
\&[ -n "$CONFIG_SOURCE" ] || CONFIG_SOURCE=provided
\&
\&[ -f "$CONFIG" ] || {
\&	printf 'kernel-profile: config not found: %s\\n' "$CONFIG" >&2
\&	exit 1
\&}
\&
\&failed=0
\&while IFS= read -r requirement; do
\&	case "$requirement" in
\&	''|'#'*) continue ;;
\&	esac
\&	if grep -qxF "$requirement" "$CONFIG"; then
\&		continue
\&	fi
\&	case "$requirement" in
\&	CONFIG_*=m)
\&		# A built-in driver is stronger than a module requirement.
\&		alt=${requirement%=m}=y
\&		grep -qxF "$alt" "$CONFIG" && continue
\&		;;
\&	CONFIG_*=n)
\&		alt="# ${requirement%=n} is not set"
\&		grep -qxF "$alt" "$CONFIG" && continue
\&		;;
\&	esac
\&	printf 'kernel-profile: missing %s in %s\\n' "$requirement" "$CONFIG" >&2
\&	failed=1
\&done < "$PROFILE"
\&[ "$failed" -eq 0 ] || exit 1
\&
\&printf 'kernel-profile: image and %s config satisfy the hardware profile\\n' \\
\&	"$CONFIG_SOURCE"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/core7-grub-bootstrap.cfg"
.ft CR
.ps 7
.vs 8
.nf
\&search --no-floppy --label CORE7_EFI --set=root
\&configfile /grub.cfg

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/core7-grub.cfg"
.ft CR
.ps 7
.vs 8
.nf
\&search --no-floppy --label CORE7_EFI --set=root
\&set timeout=3
\&menuentry "Core7" {
\&    linux /vmlinuz console=tty0 console=ttyS0,115200 rdinit=/init core7.root=LABEL=CORE7_SYS
\&    initrd /core7.initrd
\&}

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/extract-ikconfig.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Extract the IKCONFIG blob embedded in a bzImage.
\&#
\&# The kernel stores its .config as gzip data between the IKCFG_ST and IKCFG_ED
\&# markers in the decompressed vmlinux image.  bzImage itself is a gzip stream,
\&# so first decompress the payload, then locate the markers.
\&set -eu
\&
\&KERNEL=${1:?usage: extract-ikconfig KERNEL}
\&TMP=$(mktemp -d "${TMPDIR:-/tmp}/core7-ikconfig.XXXXXX")
\&trap 'rm -rf "$TMP"' EXIT HUP INT TERM
\&
\&[ -f "$KERNEL" ] || {
\&	printf 'extract-ikconfig: missing %s\\n' "$KERNEL" >&2
\&	exit 1
\&}
\&
\&perl -0777 -ne '
\&	my $magic = "\\x1f\\x8b\\x08";
\&	my $pos = 0;
\&	while (($pos = index($_, $magic, $pos)) >= 0) {
\&		print "$pos\\n";
\&		$pos += 3;
\&	}
\&' "$KERNEL" > "$TMP/offsets"
\&
\&[ -s "$TMP/offsets" ] || {
\&	printf 'extract-ikconfig: no gzip payload in %s\\n' "$KERNEL" >&2
\&	exit 1
\&}
\&
\&tries=0
\&while IFS= read -r offset; do
\&	tries=$((tries + 1))
\&	[ "$tries" -le 8 ] || break
\&
\&	tail -c +$((offset + 1)) "$KERNEL" 2>/dev/null | \\
\&		gzip -dc > "$TMP/vmlinux" 2>/dev/null || true
\&	[ -s "$TMP/vmlinux" ] || continue
\&
\&	start=$(LC_ALL=C grep -abo 'IKCFG_ST' "$TMP/vmlinux" 2>/dev/null | \\
\&		head -n 1 | cut -d: -f1 || true)
\&	[ -n "$start" ] || continue
\&
\&	tail -c +$((start + 9)) "$TMP/vmlinux" 2>/dev/null | \\
\&		gzip -dc > "$TMP/config" 2>/dev/null || true
\&	[ -s "$TMP/config" ] || continue
\&
\&	cat "$TMP/config"
\&	exit 0
\&done < "$TMP/offsets"
\&
\&printf 'extract-ikconfig: no embedded config in %s\\n' "$KERNEL" >&2
\&exit 1

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/gen-kernel-config.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Regenerate kernel/configs/x86_64-hardware.config from x86_64_defconfig plus
\&# the checked-in hardware fragment.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&LINUX_VERSION=${LINUX_VERSION:-6.6.21}
\&SRC=${LINUX_SRC:-"$OS_ROOT/vendor/linux/$LINUX_VERSION"}
\&BUILD=${LINUX_BUILD:-"$OS_ROOT/build/linux/$LINUX_VERSION"}
\&FRAGMENT=${CORE7_KERNEL_FRAGMENT:-"$OS_ROOT/kernel/configs/x86_64-hardware.fragment"}
\&OUT=${CORE7_KERNEL_CONFIG_OUT:-"$OS_ROOT/kernel/configs/x86_64-hardware.config"}
\&
\&[ -f "$SRC/Makefile" ] || {
\&	printf 'gen-kernel-config: missing source (run scripts/sync-linux.sh)\\n' >&2
\&	exit 1
\&}
\&[ -f "$FRAGMENT" ] || {
\&	printf 'gen-kernel-config: missing fragment: %s\\n' "$FRAGMENT" >&2
\&	exit 1
\&}
\&
\&mkdir -p "$BUILD" "$(dirname -- "$OUT")"
\&make -s -C "$SRC" O="$BUILD" defconfig
\&sh "$SRC/scripts/kconfig/merge_config.sh" -m -O "$BUILD" \\
\&	"$BUILD/.config" "$FRAGMENT"
\&make -s -C "$SRC" O="$BUILD" olddefconfig
\&cp "$BUILD/.config" "$OUT"
\&printf 'gen-kernel-config: wrote %s\\n' "$OUT"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/host-pkg-config"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# pkg-config wrapper for the kernel build.
\&#
\&# Most hosts have elfutils-devel installed, in which case the real
\&# pkg-config is used.  When the headers live outside the system prefix, set
\&# CORE7_LIBELF_INCLUDE and CORE7_LIBELF_LIBDIR (or CORE7_LIBELF_LIBS).
\&set -eu
\&
\&if [ "${1:-}" = "libelf" ]; then
\&	case "${2:-}" in
\&	--cflags)
\&		printf '%s\\n' "-I${CORE7_LIBELF_INCLUDE:?CORE7_LIBELF_INCLUDE is not set}"
\&		exit 0
\&		;;
\&	--libs)
\&		if [ -n "${CORE7_LIBELF_LIBS:-}" ]; then
\&			printf '%s\\n' "$CORE7_LIBELF_LIBS"
\&		else
\&			printf '%s\\n' \\
\&			    "-L${CORE7_LIBELF_LIBDIR:?CORE7_LIBELF_LIBDIR is not set} -lelf -l:libzstd.so.1 -l:libz.so.1"
\&		fi
\&		exit 0
\&		;;
\&	esac
\&fi
\&
\&exec pkg-config "$@"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/mkinitramfs.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Build the Core7 initramfs.  The persistent root image is excluded, while the
\&# storage and HID modules needed before the root pivot are kept.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&ROOTFS=${ROOTFS:-"$OS_ROOT/rootfs"}
\&OUT=${1:-"$OS_ROOT/build/initramfs.img.gz"}
\&LINUX_VERSION=${LINUX_VERSION:-6.6.21}
\&KREL=${KERNELRELEASE:-}
\&mkdir -p "$OS_ROOT/build"
\&# Keep the staging tree under build/ so the normal clean rule removes it.
\&STAGE=$(mktemp -d "$OS_ROOT/build/initramfs-stage.XXXXXX")
\&trap 'rm -rf "$STAGE"' EXIT HUP INT TERM
\&
\&[ -d "$ROOTFS" ] || {
\&	printf 'mkinitramfs: missing rootfs at %s\\n' "$ROOTFS" >&2
\&	exit 1
\&}
\&[ -x "$ROOTFS/init" ] || \\
\&	printf 'mkinitramfs: warning: %s/init is missing or not executable\\n' \\
\&	    "$ROOTFS" >&2
\&
\&if [ -z "$KREL" ]; then
\&	if [ -f "$OS_ROOT/build/linux/$LINUX_VERSION/include/config/kernel.release" ]; then
\&		KREL=$(cat "$OS_ROOT/build/linux/$LINUX_VERSION/include/config/kernel.release")
\&	else
\&		KREL=$LINUX_VERSION
\&	fi
\&fi
\&
\&mkdir -p "$(dirname -- "$OUT")"
\&case "$OUT" in
\&/*) ;;
\&*) OUT="$(pwd)/$OUT" ;;
\&esac
\&
\&# Copy the rootfs into a staging tree so the boot module whitelist below does
\&# not include the rest of /lib/modules.
\&cp -a "$ROOTFS"/. "$STAGE"/
\&rm -rf "$STAGE/lib/modules"
\&
\&if [ -n "$KREL" ] && [ -d "$ROOTFS/lib/modules/$KREL" ]; then
\&	MODSRC="$ROOTFS/lib/modules/$KREL"
\&	MODDST="$STAGE/lib/modules/$KREL"
\&	mkdir -p "$MODDST"
\&	for metadata in modules.dep modules.alias modules.builtin modules.order \\
\&	    modules.softdep modules.devname modules.builtin.modinfo; do
\&		[ -f "$MODSRC/$metadata" ] && cp -a "$MODSRC/$metadata" "$MODDST/$metadata"
\&	done
\&
\&	copy_one()
\&	{
\&		rel=$1
\&		if [ -f "$MODSRC/$rel" ]; then
\&			mkdir -p "$MODDST/$(dirname -- "$rel")"
\&			cp -a "$MODSRC/$rel" "$MODDST/$rel"
\&		fi
\&	}
\&
\&	copy_tree()
\&	{
\&		rel=$1
\&		if [ -d "$MODSRC/$rel" ]; then
\&			mkdir -p "$MODDST/$rel"
\&			cp -a "$MODSRC/$rel"/. "$MODDST/$rel"/
\&		fi
\&	}
\&
\&	# Resolve a module name (with or without .ko) to its path in the module
\&	# tree using the depmod database.
\&	find_module_path()
\&	{
\&		want=$(printf '%s' "$1" | tr '-' '_')
\&		[ -f "$MODSRC/modules.dep" ] || return 1
\&		while IFS= read -r line; do
\&			base=${line%%:*}
\&			name=${base##*/}
\&			name=${name%.ko}
\&			name=$(printf '%s' "$name" | tr '-' '_')
\&			if [ "$name" = "$want" ]; then
\&				printf '%s\\n' "$base"
\&				return 0
\&			fi
\&		done < "$MODSRC/modules.dep"
\&		return 1
\&	}
\&
\&	# Copy a module and all of its modules.dep dependencies.  This keeps the
\&	# initramfs small without guessing which helper modules are required.
\&	# Copy before recursing: POSIX shell functions have no local variables,
\&	# so the recursive call overwrites $rel.
\&	SEEN=
\&	resolve_module()
\&	{
\&		rel=$1
\&		case " $SEEN " in
\&		*" $rel "*) return 0 ;;
\&		esac
\&		SEEN="$SEEN $rel"
\&		copy_one "$rel"
\&		line=$(grep -F -m 1 "$rel:" "$MODSRC/modules.dep" 2>/dev/null || true)
\&		for dep in ${line#*:}; do
\&			resolve_module "$dep"
\&		done
\&	}
\&
\&	if [ -f "$MODSRC/modules.dep" ]; then
\&		for name in nvme virtio_blk usb-storage uas hid-generic usbhid; do
\&			rel=$(find_module_path "$name" || true)
\&			[ -n "$rel" ] && resolve_module "$rel"
\&		done
\&	else
\&		for rel in \\
\&		    kernel/drivers/nvme \\
\&		    kernel/drivers/usb/storage \\
\&		    kernel/drivers/hid \\
\&		    kernel/drivers/virtio \\
\&		    kernel/drivers/block/virtio_blk.ko \\
\&		    kernel/drivers/input; do
\&			copy_tree "$rel"
\&		done
\&	fi
\&fi
\&
\&# The installer payloads are added to the ISO separately; they must not be
\&# embedded recursively in the initramfs.
\&rm -f "$STAGE/packages/core7-rootfs.ext4" "$STAGE/packages/core7-esp.fat" \\
\&    "$STAGE/packages/core7-bios-boot.img" "$STAGE/packages/core7-bios-core.img"
\&
\&(
\&	cd "$STAGE"
\&	find . ! -name '.gitkeep' -print0 \\
\&		| LC_ALL=C sort -z \\
\&		| cpio --null -o -H newc --owner=0:0 --quiet \\
\&		| gzip -9 > "$OUT"
\&)
\&
\&printf 'mkinitramfs: wrote %s\\n' "$OUT"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/mkrootfs-image.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Create the persistent ext4 filesystem image used by the installer.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&ROOTFS=${ROOTFS:-"$OS_ROOT/rootfs"}
\&OUT=${1:-"$OS_ROOT/build/core7-rootfs.ext4"}
\&SIZE_MB=${CORE7_ROOTFS_SIZE_MB:-768}
\&FIRMWARE_DIR=${CORE7_FIRMWARE_DIR:-"$OS_ROOT/firmware/staged"}
\&UPDATE_PUBLIC_KEY=${CORE7_UPDATE_PUBLIC_KEY:-}
\&CPM_PUBLIC_KEY=${CPM_REPOSITORY_PUBLIC_KEY:-}
\&STAGE=$(mktemp -d "${TMPDIR:-/tmp}/core7-rootfs.XXXXXX")
\&TEMP="$OUT.tmp.$$"
\&TAR="$OUT.tmp.$$.tar"
\&trap 'rm -rf "$STAGE" "$TEMP" "$TAR"' EXIT HUP INT TERM
\&
\&[ -d "$ROOTFS" ] || {
\&	printf 'mkrootfs-image: missing rootfs at %s\\n' "$ROOTFS" >&2
\&	exit 1
\&}
\&command -v mkfs.ext4 >/dev/null 2>&1 || {
\&	printf 'mkrootfs-image: mkfs.ext4 is required on the build host\\n' >&2
\&	exit 1
\&}
\&
\&mkdir -p "$STAGE/packages" "$(dirname -- "$OUT")"
\&cp -a "$ROOTFS"/. "$STAGE"/
\&if [ -n "$UPDATE_PUBLIC_KEY" ]; then
\&	[ -f "$UPDATE_PUBLIC_KEY" ] || {
\&		printf 'mkrootfs-image: update public key not found: %s\\n' \\
\&		    "$UPDATE_PUBLIC_KEY" >&2
\&		exit 1
\&	}
\&	install -d "$STAGE/etc/core7"
\&	install -m 0644 "$UPDATE_PUBLIC_KEY" "$STAGE/etc/core7/update.pub"
\&fi
\&if [ -n "$CPM_PUBLIC_KEY" ]; then
\&	[ -f "$CPM_PUBLIC_KEY" ] || {
\&		printf 'mkrootfs-image: CPM repository public key not found: %s\\n' \\
\&		    "$CPM_PUBLIC_KEY" >&2
\&		exit 1
\&	}
\&	install -d "$STAGE/etc/cpm"
\&	install -m 0644 "$CPM_PUBLIC_KEY" "$STAGE/etc/cpm/repository.pub"
\&fi
\&# Firmware is deliberately staged from an explicit directory. Distribution
\&# firmware has separate licensing and hardware coverage, so it must not be
\&# silently copied from the build host.
\&if [ -d "$FIRMWARE_DIR" ]; then
\&	install -d "$STAGE/lib/firmware"
\&	cp -a "$FIRMWARE_DIR"/. "$STAGE/lib/firmware"/
\&fi
\&# These are installer payloads, not files that should be recursively embedded
\&# in the installed root filesystem.
\&rm -f "$STAGE/packages/core7-rootfs.ext4" "$STAGE/packages/core7-esp.fat" \\
\&    "$STAGE/packages/core7-bios-boot.img" "$STAGE/packages/core7-bios-core.img"
\&
\&# The image is built by an unprivileged user, so copying the staging tree with
\&# cp -a would leave every path owned by the build account.  Installed files
\&# must belong to root: a user-owned /etc/passwd is a security bug, and the
\&# setuid toybox multicall only works when it is owned by root rather than uid
\&# 1000.  Feed mkfs.ext4 a tar stream whose owner/group are forced to 0; the
\&# tarball input preserves modes, symlinks and the setuid bits without needing
\&# fakeroot or root privileges on the build host.
\&
\&USED_MB=$(du -sm "$STAGE" | cut -f1)
\&if [ "$USED_MB" -ge "$SIZE_MB" ]; then
\&	printf 'mkrootfs-image: rootfs uses %s MiB, image is %s MiB\\n' \\
\&	    "$USED_MB" "$SIZE_MB" >&2
\&	printf 'mkrootfs-image: raise CORE7_ROOTFS_SIZE_MB\\n' >&2
\&	exit 1
\&fi
\&
\&tar --owner=0 --group=0 --numeric-owner -C "$STAGE" -cf "$TAR" .
\&truncate -s "${SIZE_MB}M" "$TEMP"
\&mkfs.ext4 -F -q -L CORE7_SYS -m 0 -d "$TAR" "$TEMP"
\&mv -f "$TEMP" "$OUT"
\&printf 'mkrootfs-image: wrote %s (%s MiB, label CORE7_SYS)\\n' \\
\&	"$OUT" "$SIZE_MB"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/publish-cpm-release.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&set -eu
\&
\&HERE=$(cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(cd -- "$HERE/.." && pwd)
\&GH_REPO=${CPM_GITHUB_REPO:-core7l/core7-packages}
\&VERSION=${CPM_VERSION:-7.6-1}
\&TAG=${CPM_RELEASE_TAG:-v$VERSION}
\&TEMP=$(mktemp -d /tmp/core7-cpm-release.XXXXXX)
\&REPO="$TEMP/repo"
\&trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
\&
\&command -v gh >/dev/null 2>&1 || {
\&	printf 'publish-cpm-release: gh is required\\n' >&2
\&	exit 1
\&}
\&[ -n "${CPM_SIGNING_KEY:-}" ] || {
\&	printf 'publish-cpm-release: CPM_SIGNING_KEY is required\\n' >&2
\&	exit 1
\&}
\&[ -f "$CPM_SIGNING_KEY" ] || {
\&	printf 'publish-cpm-release: signing key not found: %s\\n' "$CPM_SIGNING_KEY" >&2
\&	exit 1
\&}
\&gh release view "$TAG" --repo "$GH_REPO" >/dev/null 2>&1 && {
\&	printf 'publish-cpm-release: release already exists: %s\\n' "$TAG" >&2
\&	exit 1
\&}
\&
\&CPM_REPO="$REPO" CPM_VERSION="$VERSION" CPM_SIGNING_KEY="$CPM_SIGNING_KEY" \\
\&	make -C "$OS_ROOT" packages
\&(
\&	cd "$REPO"
\&	sha256sum ./*.cpm > SHA256SUMS
\&)
\&
\&gh release create "$TAG" --repo "$GH_REPO" --title "Core7 packages $VERSION" \\
\&	--latest --notes "Core7 x86_64-linux-musl packages for $VERSION." \\
\&	"$REPO/INDEX" "$REPO/INDEX.sig" "$REPO/SHA256SUMS" "$REPO"/*.cpm
\&printf 'publish-cpm-release: published %s to %s\\n' "$TAG" "$GH_REPO"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/run-qemu.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&set -eu
\&
\&HERE=$(cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(cd -- "$HERE/.." && pwd)
\&KERNEL=${KERNEL:-"$OS_ROOT/boot/vmlinuz"}
\&INITRD=${INITRD:-"$OS_ROOT/build/initramfs.img.gz"}
\&MEM=${QEMU_MEM:-512M}
\&DISK=${QEMU_DISK:-}
\&BIOS=${QEMU_BIOS:-}
\&VARS=${QEMU_VARS:-}
\&
\&KVM_FLAGS=""
\&if [ -w /dev/kvm ]; then
\&	KVM_FLAGS="-enable-kvm -cpu host"
\&fi
\&
\&CMDLINE="console=ttyS0,115200 rdinit=/init quiet"
\&if [ "${QEMU_INSTALLER:-0}" = 1 ]; then
\&	CMDLINE="$CMDLINE core7.install=1"
\&fi
\&
\&# With QEMU_DISK the firmware boots the image from the disk and the kernel and
\&# initramfs come from the ESP.  Otherwise boot the host-built kernel directly.
\&if [ -n "$DISK" ]; then
\&	[ -f "$DISK" ] || {
\&		printf 'run-qemu: missing disk image at %s\\n' "$DISK" >&2
\&		exit 1
\&	}
\&else
\&	[ -f "$KERNEL" ] || {
\&		printf 'run-qemu: missing kernel at %s\\n' "$KERNEL" >&2
\&		exit 1
\&	}
\&	[ -f "$INITRD" ] || {
\&		printf 'run-qemu: missing initramfs at %s (run make initramfs first)\\n' \\
\&		    "$INITRD" >&2
\&		exit 1
\&	}
\&fi
\&
\&UEFI=0
\&if [ -n "$BIOS" ]; then
\&	[ -f "$BIOS" ] || {
\&		printf 'run-qemu: missing firmware at %s\\n' "$BIOS" >&2
\&		exit 1
\&	}
\&	case "$BIOS" in
\&	*[Cc][Oo][Dd][Ee].fd)
\&		# EDK2/OVMF split firmware: the code fd must be mapped through
\&		# pflash together with a writable variable store.  Passing it to
\&		# -bios only works for a single combined image.
\&		if [ -z "$VARS" ]; then
\&			dir=$(dirname -- "$BIOS")
\&			for candidate in "$dir/edk2-x86_64-vars.fd" \\
\&			    "$dir/edk2-i386-vars.fd" "$dir/OVMF_VARS.fd" \\
\&			    "$dir/OVMF_VARS.secboot.fd"; do
\&				if [ -f "$candidate" ]; then
\&					VARS=$candidate
\&					break
\&				fi
\&			done
\&		fi
\&		[ -n "$VARS" ] && [ -f "$VARS" ] || {
\&			printf 'run-qemu: no writable UEFI varstore found; set QEMU_VARS\\n' >&2
\&			exit 1
\&		}
\&		UEFI=1
\&		;;
\&	esac
\&fi
\&
\&# Keep the caller's extra arguments first and append the generated ones so
\&# every value stays a single argument.
\&set -- "$@" -m "$MEM" -nographic -no-reboot
\&if [ -n "$DISK" ]; then
\&	set -- "$@" -drive "file=$DISK,format=raw,if=virtio"
\&else
\&	set -- "$@" -kernel "$KERNEL" -initrd "$INITRD" -append "$CMDLINE"
\&fi
\&if [ -n "$BIOS" ]; then
\&	if [ "$UEFI" = 1 ]; then
\&		VARSFILE="$OS_ROOT/build/qemu-uefi-vars.fd"
\&		if [ ! -f "$VARSFILE" ] || \\
\&		    [ "$(wc -c < "$VARSFILE")" != "$(wc -c < "$VARS")" ]; then
\&			cp "$VARS" "$VARSFILE"
\&			chmod u+w "$VARSFILE"
\&		fi
\&		set -- "$@" -machine q35 \\
\&		    -drive "if=pflash,format=raw,readonly=on,file=$BIOS" \\
\&		    -drive "if=pflash,format=raw,file=$VARSFILE"
\&	else
\&		set -- "$@" -bios "$BIOS"
\&	fi
\&fi
\&
\&# shellcheck disable=SC2086
\&exec qemu-system-x86_64 $KVM_FLAGS "$@"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/stage-desktop-runtime.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Stage the already-built desktop runtime into the persistent-root payload.
\&set -eu
\&
\&prog=${0##*/}
\&die() { printf '%s: %s\\n' "$prog" "$*" >&2; exit 1; }
\&
\&self=$0
\&while [ -L "$self" ]; do
\&	link=$(readlink -- "$self")
\&	case "$link" in
\&	/*) self=$link ;;
\&	*) self=$(dirname -- "$self")/$link ;;
\&	esac
\&done
\&root=$(cd -- "$(dirname -- "$self")/.." && pwd)
\&sysroot=${CORE7_SYSROOT:-$root/toolchain/x86_64-linux-musl}
\&rootfs=${ROOTFS:-$root/rootfs}
\&
\&[ -d "$sysroot/lib" ] || die "target library directory not found: $sysroot/lib"
\&[ -d "$rootfs" ] || die "rootfs not found: $rootfs"
\&command -v find >/dev/null 2>&1 || die 'find is required'
\&command -v readelf >/dev/null 2>&1 || die 'readelf is required'
\&
\&install -d "$rootfs/lib" "$rootfs/usr/bin" "$rootfs/usr/libexec"
\&
\&# Copy shared objects and their symlinks only. Headers, archives, pkg-config
\&# files and build tools stay in the build sysroot and never enter the image.
\&find "$sysroot/lib" -maxdepth 1 \\( -type f -o -type l \\) \\
\&	-name 'lib*.so*' -exec cp -a {} "$rootfs/lib/" \\;
\&
\&if [ -d "$sysroot/lib/dri" ]; then
\&	install -d "$rootfs/lib/dri"
\&	cp -a "$sysroot/lib/dri"/. "$rootfs/lib/dri/"
\&fi
\&
\&for gui_bin in tinywl; do
\&	if [ -x "$sysroot/bin/$gui_bin" ]; then
\&		install -m 0755 "$sysroot/bin/$gui_bin" "$rootfs/usr/bin/$gui_bin"
\&	fi
\&done
\&if [ -x "$sysroot/bin/seatd" ]; then
\&	install -d "$rootfs/usr/sbin"
\&	install -m 0755 "$sysroot/bin/seatd" "$rootfs/usr/sbin/seatd"
\&fi
\&
\&# The target compiler emits the musl interpreter as /lib/ld-musl-x86_64.so.1.
\&# The sysroot's libc.so is that interpreter for this tree, so expose the
\&# canonical runtime name without duplicating the loader binary.
\&ln -sfn libc.so "$rootfs/lib/ld-musl-x86_64.so.1"
\&
\&for tool in gio gapplication gsettings; do
\&	if [ -x "$sysroot/bin/$tool" ]; then
\&		install -m 0755 "$sysroot/bin/$tool" "$rootfs/usr/bin/$tool"
\&	fi
\&done
\&if [ -x "$sysroot/libexec/gio-launch-desktop" ]; then
\&	install -m 0755 "$sysroot/libexec/gio-launch-desktop" \\
\&		"$rootfs/usr/libexec/gio-launch-desktop"
\&fi
\&
\&for executable in "$rootfs/usr/bin/gio" "$rootfs/usr/bin/gapplication" \\
\&	"$rootfs/usr/bin/gsettings" "$rootfs/usr/libexec/gio-launch-desktop"; do
\&	[ -x "$executable" ] || continue
\&	interpreter=$(readelf -l "$executable" | awk '/Requesting program interpreter:/ {gsub(/[][]/, "", $NF); print $NF}')
\&	[ "$interpreter" = '/lib/ld-musl-x86_64.so.1' ] || \\
\&		die "unexpected interpreter in $executable: ${interpreter:-missing}"
\&done
\&
\&printf '%s\\n' 'Core7 desktop runtime staged into the rootfs.'

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/stage-firmware.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Stage a curated vendor-firmware set for the Core7 root image.
\&#
\&# Firmware is not redistributed in the source tree.  This script copies the
\&# hardware families that the embedded kernel drivers can use from a local
\&# firmware tree (usually /lib/firmware) and adds the signed wireless
\&# regulatory database.  Override the source with CORE7_FIRMWARE_SOURCE.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&SRC=${CORE7_FIRMWARE_SOURCE:-/lib/firmware}
\&DEST=${1:-"$OS_ROOT/firmware/staged"}
\&REGDB_VERSION=2026.09.03
\&REGDB_SHA256=b22e0901227b820cd1c280abe681a15b773a5103a5e10dc442e94ebb34cbf58d
\&TMP=$(mktemp -d "${TMPDIR:-/tmp}/core7-firmware.XXXXXX")
\&trap 'rm -rf "$TMP"' EXIT HUP INT TERM
\&
\&# Keep a previously staged regulatory database available for repeat/offline
\&# builds.  The database is still replaced whenever the source tree provides a
\&# newer local copy.
\&SAVED_REGDB="$TMP/regulatory.db"
\&SAVED_REGDB_SIG="$TMP/regulatory.db.p7s"
\&[ -f "$DEST/regulatory.db" ] && cp -a "$DEST/regulatory.db" "$SAVED_REGDB"
\&[ -f "$DEST/regulatory.db.p7s" ] && cp -a "$DEST/regulatory.db.p7s" "$SAVED_REGDB_SIG"
\&
\&copy_dir()
\&{
\&	rel=$1
\&	[ -d "$SRC/$rel" ] || return 0
\&	mkdir -p "$DEST/$(dirname -- "$rel")"
\&	cp -a "$SRC/$rel" "$DEST/$rel"
\&}
\&
\&copy_glob()
\&{
\&	pattern=$1
\&	dest=$2
\&	for file in "$SRC"/$pattern; do
\&		[ -e "$file" ] || [ -L "$file" ] || continue
\&		mkdir -p "$dest"
\&		cp -a "$file" "$dest/"
\&	done
\&}
\&
\&if [ ! -d "$SRC" ] && [ -d /usr/lib/firmware ]; then
\&	SRC=/usr/lib/firmware
\&fi
\&if [ ! -d "$SRC" ]; then
\&	printf 'stage-firmware: firmware tree not found at %s\\n' "$SRC" >&2
\&	printf 'stage-firmware: set CORE7_FIRMWARE_SOURCE to a licensed firmware tree\\n' >&2
\&	exit 1
\&fi
\&
\&rm -rf "$DEST"
\&mkdir -p "$DEST"
\&
\&# Intel Wi-Fi and Bluetooth, Realtek, Qualcomm Atheros, MediaTek, Broadcom,
\&# and the common AMD/Intel GPU firmware families.
\&copy_dir intel/iwlwifi
\&copy_glob 'iwlwifi-*' "$DEST"
\&copy_glob '*.pnvm*' "$DEST"
\&copy_glob 'intel/ibt-*' "$DEST/intel"
\&
\&for dir in rtl_nic rtl_bt rtlwifi rtw88 rtw89 ath10k ath11k mediatek \\
\&    amdgpu i915 radeon brcm libertas mwl8k ath6k; do
\&	copy_dir "$dir"
\&done
\&
\&# Older USB/PCI Wi-Fi adapters keep their firmware at the top level.
\&copy_glob 'ar9271.fw*' "$DEST"
\&copy_glob 'ar7010*.fw*' "$DEST"
\&copy_glob 'ar9170*.fw*' "$DEST"
\&copy_glob 'carl9170-1.fw*' "$DEST"
\&copy_glob 'htc_*.fw*' "$DEST"
\&
\&# cfg80211 needs the signed regulatory database.  Prefer the local copy and
\&# fall back to the upstream release with a pinned checksum.
\&if [ -f "$SRC/regulatory.db" ]; then
\&	cp -a "$SRC/regulatory.db" "$DEST/"
\&	[ -f "$SRC/regulatory.db.p7s" ] && cp -a "$SRC/regulatory.db.p7s" "$DEST/"
\&	[ -f "$SRC/regulatory.db.p7s" ] || [ ! -f "$SAVED_REGDB_SIG" ] ||
\&		cp -a "$SAVED_REGDB_SIG" "$DEST/regulatory.db.p7s"
\&elif [ -f "$SAVED_REGDB" ]; then
\&	cp -a "$SAVED_REGDB" "$DEST/regulatory.db"
\&	[ -f "$SAVED_REGDB_SIG" ] && cp -a "$SAVED_REGDB_SIG" "$DEST/regulatory.db.p7s"
\&else
\&	tarball="$TMP/wireless-regdb-$REGDB_VERSION.tar.xz"
\&	url="https://www.kernel.org/pub/software/network/wireless-regdb/wireless-regdb-$REGDB_VERSION.tar.xz"
\&	printf 'stage-firmware: downloading %s\\n' "$url"
\&	curl -fsSL --max-time 180 -o "$tarball" "$url"
\&	printf '%s  %s\\n' "$REGDB_SHA256" "$tarball" | sha256sum -c -
\&	tar -xJf "$tarball" -C "$TMP" \\
\&	    "wireless-regdb-$REGDB_VERSION/regulatory.db" \\
\&	    "wireless-regdb-$REGDB_VERSION/regulatory.db.p7s"
\&	cp "$TMP/wireless-regdb-$REGDB_VERSION/regulatory.db" "$DEST/"
\&	cp "$TMP/wireless-regdb-$REGDB_VERSION/regulatory.db.p7s" "$DEST/"
\&fi
\&
\&printf 'stage-firmware: staged %s (%s)\\n' "$DEST" \\
\&    "$(du -sh "$DEST" | cut -f1)"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/sync-fastfetch.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Fetch the pinned fastfetch source used by the Core7 fetch port.
\&set -eu
\&
\&CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
\&FASTFETCH_VERSION=${FASTFETCH_VERSION:-2.71.0}
\&FASTFETCH_SHA256=${FASTFETCH_SHA256:-e71d93de41e8e4b2554c36d2ae51758112a21ecf3a8c98605a2c689251e62987}
\&DIST="$CORE7_ROOT/dist"
\&VENDOR="$CORE7_ROOT/vendor/fastfetch/$FASTFETCH_VERSION"
\&TARBALL="$DIST/fastfetch-$FASTFETCH_VERSION.tar.gz"
\&URL="https://github.com/fastfetch-cli/fastfetch/archive/refs/tags/$FASTFETCH_VERSION.tar.gz"
\&
\&if [ "${1:-}" = "--check" ]; then
\&	test -f "$VENDOR/CMakeLists.txt" || {
\&		printf 'sync-fastfetch: missing source (run scripts/sync-fastfetch.sh)\\n' >&2
\&		exit 1
\&	}
\&	exit 0
\&fi
\&
\&mkdir -p "$DIST" "$(dirname -- "$VENDOR")"
\&if [ ! -f "$TARBALL" ]; then
\&	printf 'sync-fastfetch: downloading %s\\n' "$URL"
\&	curl -fL --retry 2 "$URL" -o "$TARBALL.part"
\&	mv "$TARBALL.part" "$TARBALL"
\&fi
\&printf '%s  %s\\n' "$FASTFETCH_SHA256" "$TARBALL" | sha256sum -c -
\&
\&TEMP=$(mktemp -d "$VENDOR.tmp.XXXXXX")
\&trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
\&tar -xzf "$TARBALL" -C "$TEMP" --strip-components=1
\&rm -rf "$VENDOR"
\&mv "$TEMP" "$VENDOR"
\&trap - EXIT HUP INT TERM
\&printf 'sync-fastfetch: vendor/fastfetch/%s ready\\n' "$FASTFETCH_VERSION"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/sync-firmware.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Stage a curated linux-firmware subset into firmware/staged/ for Core7.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&OUT_DIR=${CORE7_FIRMWARE_DIR:-"$OS_ROOT/firmware/staged"}
\&SRC_DIR=${CORE7_FIRMWARE_SOURCE:-"/lib/firmware"}
\&
\&if [ ! -d "$SRC_DIR" ] && [ -d "/usr/lib/firmware" ]; then
\&	SRC_DIR="/usr/lib/firmware"
\&fi
\&
\&[ -d "$SRC_DIR" ] || {
\&	printf 'sync-firmware: source firmware directory not found (%s)\\n' "$SRC_DIR" >&2
\&	exit 1
\&}
\&
\&mkdir -p "$OUT_DIR"
\&
\&copy_glob() {
\&	subdir=$1
\&	pattern=$2
\&	if [ -n "$subdir" ]; then
\&		[ -d "$SRC_DIR/$subdir" ] || return 0
\&		mkdir -p "$OUT_DIR/$subdir"
\&		for f in "$SRC_DIR/$subdir"/$pattern; do
\&			[ -e "$f" ] || continue
\&			cp -a "$f" "$OUT_DIR/$subdir/"
\&		done
\&	else
\&		for f in "$SRC_DIR"/$pattern; do
\&			[ -e "$f" ] || continue
\&			cp -a "$f" "$OUT_DIR/"
\&		done
\&	fi
\&}
\&
\&# Wi-Fi: Intel, Realtek, Qualcomm Atheros, MediaTek
\&copy_glob "" "iwlwifi-*.ucode*"
\&copy_glob "" "iwlwifi-*.pnvm*"
\&copy_glob "rtw88" "*"
\&copy_glob "ath10k" "*"
\&copy_glob "ath11k" "*"
\&copy_glob "mediatek" "mt7921*"
\&copy_glob "mediatek" "WIFI_*"
\&copy_glob "mediatek" "BT_RAM_CODE_MT7921*"
\&copy_glob "mediatek" "mt76*"
\&
\&# Ethernet NICs: Realtek
\&copy_glob "rtl_nic" "*"
\&
\&# GPUs: AMD and Intel
\&copy_glob "amdgpu" "*"
\&copy_glob "i915" "*"
\&
\&# Bluetooth: Intel and Realtek
\&copy_glob "intel" "ibt-*"
\&copy_glob "rtl_bt" "*"
\&
\&# Regulatory database for cfg80211
\&if [ -f "$SRC_DIR/regulatory.db" ] || [ -f "$SRC_DIR/regulatory.db.zst" ]; then
\&	copy_glob "" "regulatory.db*"
\&elif command -v curl >/dev/null 2>&1; then
\&	curl -fsSL -o "$OUT_DIR/regulatory.db" \\
\&	    "https://git.kernel.org/pub/scm/linux/kernel/git/sforshee/wireless-regdb.git/plain/regulatory.db" || true
\&	curl -fsSL -o "$OUT_DIR/regulatory.db.p7s" \\
\&	    "https://git.kernel.org/pub/scm/linux/kernel/git/sforshee/wireless-regdb.git/plain/regulatory.db.p7s" || true
\&fi
\&
\&printf 'sync-firmware: staged %s in %s\\n' "$(du -sh "$OUT_DIR" | cut -f1)" "$OUT_DIR"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/sync-linux.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Fetch and unpack the pinned Linux kernel source used by Core7.
\&set -eu
\&
\&CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
\&LINUX_VERSION=${LINUX_VERSION:-6.6.21}
\&LINUX_SHA256=${LINUX_SHA256:-ee0b430148da94d2b13608b8d80b007b7d281dc90e3f19b63cf9a9943810e457}
\&DIST="$CORE7_ROOT/dist"
\&VENDOR="$CORE7_ROOT/vendor/linux/$LINUX_VERSION"
\&TARBALL="$DIST/linux-$LINUX_VERSION.tar.xz"
\&URL="https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-$LINUX_VERSION.tar.xz"
\&
\&if [ "${1:-}" = "--check" ]; then
\&	test -f "$VENDOR/Makefile" || {
\&		printf 'sync-linux: missing source (run scripts/sync-linux.sh)\\n' >&2
\&		exit 1
\&	}
\&	exit 0
\&fi
\&
\&mkdir -p "$DIST" "$(dirname -- "$VENDOR")"
\&if [ ! -f "$TARBALL" ]; then
\&	printf 'sync-linux: downloading %s\\n' "$URL"
\&	curl -fL --retry 2 "$URL" -o "$TARBALL.part"
\&	mv "$TARBALL.part" "$TARBALL"
\&fi
\&printf '%s  %s\\n' "$LINUX_SHA256" "$TARBALL" | sha256sum -c -
\&
\&TEMP=$(mktemp -d "$VENDOR.tmp.XXXXXX")
\&trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
\&tar -xJf "$TARBALL" -C "$TEMP" --strip-components=1
\&rm -rf "$VENDOR"
\&mv "$TEMP" "$VENDOR"
\&trap - EXIT HUP INT TERM
\&printf 'sync-linux: vendor/linux/%s ready\\n' "$LINUX_VERSION"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/sync-oksh.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Fetch the pinned upstream oksh source used for the Core7 /bin/sh port.
\&set -eu
\&
\&CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
\&OKSH_COMMIT=${OKSH_COMMIT:-15f69e430e27eebee4dd9eb5c1fd570804ab15bd}
\&OKSH_SHA256=${OKSH_SHA256:-bd35eff59e5354f5c1f145e6f7c3e0bd87bad872bba7c28c6aa4304177373c6e}
\&DIST="$CORE7_ROOT/dist"
\&VENDOR="$CORE7_ROOT/vendor/oksh/7.9"
\&TARBALL="$DIST/oksh-$OKSH_COMMIT.tar.gz"
\&URL="https://codeload.github.com/ibara/oksh/tar.gz/$OKSH_COMMIT"
\&
\&if [ "${1:-}" = "--check" ]; then
\&	[ -f "$VENDOR/configure" ] || {
\&		printf 'sync-oksh: missing vendor/oksh/7.9 (run without --check)\\n' >&2
\&		exit 1
\&	}
\&	exit 0
\&fi
\&
\&mkdir -p "$DIST" "$(dirname -- "$VENDOR")"
\&if [ ! -f "$TARBALL" ]; then
\&	printf 'sync-oksh: fetching pinned oksh commit %s\\n' "$OKSH_COMMIT" >&2
\&	curl -fL --retry 2 -o "$TARBALL.part" "$URL"
\&	mv "$TARBALL.part" "$TARBALL"
\&fi
\&printf '%s  %s\\n' "$OKSH_SHA256" "$TARBALL" | sha256sum -c -
\&
\&TEMP=$(mktemp -d "$VENDOR.tmp.XXXXXX")
\&trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
\&tar -xzf "$TARBALL" -C "$TEMP" --strip-components=1
\&rm -rf "$VENDOR"
\&mv "$TEMP" "$VENDOR"
\&trap - EXIT HUP INT TERM
\&printf 'sync-oksh: vendor/oksh/7.9 ready\\n'

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/sync-openbsd-installer.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&
\&# Fetch the upstream OpenBSD ramdisk installer sources used by the installer port.
\&set -eu
\&
\&CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
\&OPENBSD_COMMIT=${OPENBSD_INSTALLER_COMMIT:-f41179a5d9c0e5057fe52ec6e7b5c06ddfb2b30d}
\&INSTALL_SUB_SHA256=${INSTALL_SUB_SHA256:-f57750b3bdf8e99843814ef6991cafc45285042fce31b13f59ce66a62d72de27}
\&INSTALL_MD_SHA256=${INSTALL_MD_SHA256:-6c0220da392292dfa34b8aa8bfd37b97a94fb964207c223ef6f9b6a903c47cf2}
\&DOT_PROFILE_SHA256=${DOT_PROFILE_SHA256:-925fcc92d671714fedb1f5cc5b2a08839e84b894d25396645cea373119241b82}
\&DIST="$CORE7_ROOT/dist"
\&VENDOR="$CORE7_ROOT/vendor/openbsd-installer/$OPENBSD_COMMIT"
\&mkdir -p "$DIST" "$(dirname -- "$VENDOR")"
\&TEMP=$(mktemp -d "$VENDOR.tmp.XXXXXX")
\&trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
\&
\&if [ "${1:-}" = "--check" ]; then
\&	for file in install.sub install.md dot.profile; do
\&		test -f "$VENDOR/$file" || {
\&			printf 'sync-openbsd-installer: missing %s\\n' "$VENDOR/$file" >&2
\&			exit 1
\&		}
\&	done
\&	exit 0
\&fi
\&
\&base="https://raw.githubusercontent.com/openbsd/src/$OPENBSD_COMMIT"
\&curl -fL --retry 2 "$base/distrib/miniroot/install.sub" -o "$TEMP/install.sub"
\&curl -fL --retry 2 "$base/distrib/amd64/common/install.md" -o "$TEMP/install.md"
\&curl -fL --retry 2 "$base/distrib/miniroot/dot.profile" -o "$TEMP/dot.profile"
\&
\&printf '%s  %s\\n' "$INSTALL_SUB_SHA256" "$TEMP/install.sub" | sha256sum -c -
\&printf '%s  %s\\n' "$INSTALL_MD_SHA256" "$TEMP/install.md" | sha256sum -c -
\&printf '%s  %s\\n' "$DOT_PROFILE_SHA256" "$TEMP/dot.profile" | sha256sum -c -
\&
\&rm -rf "$VENDOR"
\&mv "$TEMP" "$VENDOR"
\&trap - EXIT HUP INT TERM
\&printf 'sync-openbsd-installer: vendor/openbsd-installer/%s ready\\n' "$OPENBSD_COMMIT"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/sync-openbsd.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# sync-openbsd.sh -- populate vendor/openbsd/<version> with upstream files.
\&#
\&# Usage:
\&#   scripts/sync-openbsd.sh [--check] [file ...]
\&#
\&# With no file arguments the files needed by the current ports are fetched.
\&# --check only verifies that they are already present.
\&#
\&# The preferred source is the official src.tar.gz, verified against a
\&# SHA256 file in dist/ when one is available.  Release tarballs for old
\&# versions are eventually removed from the mirrors; in that case the
\&# script falls back to the unversioned openbsd/src GitHub mirror and says
\&# so.  vendor/ and dist/ are intentionally not tracked by git.
\&
\&set -eu
\&
\&CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
\&VER=${OPENBSD_VER:-7.6}
\&MIRROR=${OPENBSD_MIRROR:-https://cdn.openbsd.org/pub/OpenBSD}
\&DIST="$CORE7_ROOT/dist"
\&VENDOR="$CORE7_ROOT/vendor/openbsd/$VER"
\&TARBALL="$DIST/src-$VER.tar.gz"
\&RAW_MIRROR=${OPENBSD_RAW_MIRROR:-https://raw.githubusercontent.com/openbsd/src/master}
\&
\&# Files required by the ports in this tree.
\&default_files="bin/cat/cat.c bin/echo/echo.c bin/pwd/pwd.c
\&bin/rmdir/rmdir.c bin/sync/sync.c
\&bin/sleep/sleep.c bin/hostname/hostname.c bin/kill/kill.c
\&bin/ln/ln.c bin/mkdir/mkdir.c
\&usr.bin/dirname/dirname.c usr.bin/head/head.c
\&usr.bin/env/env.c usr.bin/printf/printf.c usr.bin/seq/seq.c
\&usr.bin/tee/tee.c usr.bin/yes/yes.c usr.bin/wc/wc.c
\&usr.bin/uniq/uniq.c usr.bin/cut/cut.c
\&usr.bin/basename/basename.c usr.bin/comm/comm.c
\&usr.bin/fold/fold.c usr.bin/nl/nl.c usr.bin/paste/paste.c
\&usr.bin/expand/expand.c usr.bin/unexpand/unexpand.c
\&usr.bin/cmp/cmp.c usr.bin/cmp/extern.h usr.bin/cmp/misc.c
\&usr.bin/cmp/regular.c usr.bin/cmp/special.c
\&usr.bin/tr/tr.c usr.bin/tr/extern.h usr.bin/tr/str.c
\&usr.bin/xargs/xargs.c usr.bin/xargs/pathnames.h
\&usr.bin/xargs/strnsubst.c
\&usr.bin/touch/touch.c usr.bin/printenv/printenv.c
\&usr.bin/renice/renice.c usr.bin/what/what.c usr.bin/locale/locale.c
\&usr.bin/rev/rev.c usr.bin/cal/cal.c usr.bin/column/column.c
\&usr.bin/fmt/fmt.c
\&usr.bin/tty/tty.c usr.bin/mesg/mesg.c
\&usr.bin/true/true.c usr.bin/false/false.c
\&bin/csh/alloc.c bin/csh/char.c bin/csh/char.h bin/csh/const.c
\&bin/csh/csh.c bin/csh/csh.h bin/csh/dir.c bin/csh/dir.h bin/csh/dol.c
\&bin/csh/error.c bin/csh/exec.c bin/csh/exp.c bin/csh/extern.h
\&bin/csh/file.c bin/csh/func.c bin/csh/glob.c bin/csh/hist.c
\&bin/csh/init.c bin/csh/lex.c bin/csh/misc.c bin/csh/parse.c
\&bin/csh/pathnames.h bin/csh/proc.c bin/csh/proc.h bin/csh/sem.c
\&bin/csh/set.c bin/csh/str.c bin/csh/time.c
\&usr.bin/join/join.c usr.bin/jot/jot.c
\&usr.bin/nice/nice.c usr.bin/nohup/nohup.c"
\&
\&check=0
\&if [ "${1:-}" = "--check" ]; then
\&	check=1
\&	shift
\&fi
\&if [ $# -eq 0 ]; then
\&	# shellcheck disable=SC2086
\&	set -- $default_files
\&fi
\&
\&if [ "$check" -eq 1 ]; then
\&	missing=0
\&	for f in "$@"; do
\&		if [ ! -f "$VENDOR/$f" ]; then
\&			echo "missing: vendor/openbsd/$VER/$f" >&2
\&			missing=1
\&		fi
\&	done
\&	exit "$missing"
\&fi
\&
\&mkdir -p "$DIST" "$VENDOR"
\&
\&fetch_tarball()
\&{
\&	if [ -f "$TARBALL" ]; then
\&		return 0
\&	fi
\&	echo "sync: fetching $MIRROR/$VER/src.tar.gz" >&2
\&	if ! curl -fL --retry 2 -o "$TARBALL.part" \\
\&	    "$MIRROR/$VER/src.tar.gz"; then
\&		rm -f "$TARBALL.part"
\&		return 1
\&	fi
\&	mv "$TARBALL.part" "$TARBALL"
\&}
\&
\&if fetch_tarball; then
\&	if [ -f "$DIST/SHA256" ]; then
\&		if ! grep " src-$VER.tar.gz\\$" "$DIST/SHA256" |
\&		    (cd "$DIST" && sha256sum -c -); then
\&			echo "sync: checksum mismatch for src-$VER.tar.gz" >&2
\&			exit 1
\&		fi
\&	fi
\&	tar -xzf "$TARBALL" -C "$VENDOR" "$@"
\&else
\&	echo "sync: $VER tarball unavailable; using $RAW_MIRROR" >&2
\&	echo "sync: the mirror tracks -current, not the $VER tag" >&2
\&	for f in "$@"; do
\&		mkdir -p "$VENDOR/$(dirname "$f")"
\&		curl -fL --retry 2 -o "$VENDOR/$f" "$RAW_MIRROR/$f"
\&	done
\&fi
\&
\&for f in "$@"; do
\&	if [ ! -f "$VENDOR/$f" ]; then
\&		echo "sync: failed to populate $f" >&2
\&		exit 1
\&	fi
\&done
\&
\&echo "sync: vendor/openbsd/$VER populated ($*)"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/sync-toybox.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&
\&set -eu
\&
\&CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
\&TOYBOX_VERSION=${TOYBOX_VERSION:-0.8.12}
\&TOYBOX_SHA256=${TOYBOX_SHA256:-ad88a921133ae2231d9f2df875ec0bd42af4429145caea7d7db9e02208a6fd2e}
\&DIST="$CORE7_ROOT/dist"
\&VENDOR="$CORE7_ROOT/vendor/toybox/$TOYBOX_VERSION"
\&TARBALL="$DIST/toybox-$TOYBOX_VERSION.tar.gz"
\&URL="https://landley.net/toybox/downloads/toybox-$TOYBOX_VERSION.tar.gz"
\&
\&if [ "${1:-}" = "--check" ]; then
\&	test -f "$VENDOR/Makefile" || {
\&		printf 'sync-toybox: missing source (run scripts/sync-toybox.sh)\\n' >&2
\&		exit 1
\&	}
\&	exit 0
\&fi
\&
\&mkdir -p "$DIST" "$(dirname -- "$VENDOR")"
\&if [ ! -f "$TARBALL" ]; then
\&	curl -fL --retry 2 "$URL" -o "$TARBALL.part"
\&	mv "$TARBALL.part" "$TARBALL"
\&fi
\&printf '%s  %s\\n' "$TOYBOX_SHA256" "$TARBALL" | sha256sum -c -
\&
\&TEMP=$(mktemp -d "$VENDOR.tmp.XXXXXX")
\&trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
\&tar -xzf "$TARBALL" -C "$TEMP" --strip-components=1
\&rm -rf "$VENDOR"
\&mv "$TEMP" "$VENDOR"
\&trap - EXIT HUP INT TERM
\&printf 'sync-toybox: vendor/toybox/%s ready\\n' "$TOYBOX_VERSION"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: scripts/test-qemu-smoke.sh"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Boot the current Core7 image in QEMU and assert that userspace reaches rc.
\&set -eu
\&
\&HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
\&OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
\&DISK=${QEMU_DISK:-"$OS_ROOT/build/core7-uefi.img"}
\&TIMEOUT=${QEMU_SMOKE_TIMEOUT:-45}
\&LOG=$(mktemp "${TMPDIR:-/tmp}/core7-qemu-smoke.XXXXXX")
\&trap 'rm -f "$LOG"' EXIT HUP INT TERM
\&
\&command -v qemu-system-x86_64 >/dev/null 2>&1 || {
\&	printf 'qemu-smoke: qemu-system-x86_64 is required\\n' >&2
\&	exit 1
\&}
\&[ -f "$DISK" ] || {
\&	printf 'qemu-smoke: missing disk image: %s\\n' "$DISK" >&2
\&	printf 'qemu-smoke: build one with make disk-image\\n' >&2
\&	exit 1
\&}
\&command -v timeout >/dev/null 2>&1 || {
\&	printf 'qemu-smoke: timeout is required\\n' >&2
\&	exit 1
\&}
\&
\&status=0
\&timeout "$TIMEOUT" env QEMU_DISK="$DISK" \\
\&	"$OS_ROOT/scripts/run-qemu.sh" >"$LOG" 2>&1 || status=$?
\&if [ "$status" -ne 0 ] && [ "$status" -ne 124 ]; then
\&	cat "$LOG" >&2
\&	printf 'qemu-smoke: QEMU exited with status %s\\n' "$status" >&2
\&	exit 1
\&fi
\&
\&grep -q 'Core7 userspace ready' "$LOG" || {
\&	cat "$LOG" >&2
\&	printf 'qemu-smoke: userspace readiness marker not found\\n' >&2
\&	exit 1
\&}
\&printf 'qemu-smoke: boot completed successfully\\n'

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v

