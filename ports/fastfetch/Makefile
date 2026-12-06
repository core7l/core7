# ports/fastfetch -- fastfetch(1) built with the Core7 static musl toolchain.
#
# The detection modules that need desktop libraries (Wayland, X11, DRM, GL,
# Vulkan, D-Bus, GIO, ALSA, ImageMagick) are disabled.  Text-logo output and
# the core OS/kernel/shell/memory modules stay enabled, and the binary is
# statically linked so it runs in the rescue environment as well.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = fastfetch
PORTVER ?= 2.71.0
MASTERDIR ?= $(CORE7_ROOT)/vendor/fastfetch/$(PORTVER)
BUILD := $(CORE7_ROOT)/build/obj/fastfetch
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
JOBS ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)

LINUX_VERSION ?= 6.6.21
LINUX_SRC ?= $(CORE7_ROOT)/vendor/linux/$(LINUX_VERSION)
LINUX_BUILD ?= $(CORE7_ROOT)/build/linux/$(LINUX_VERSION)
SYSROOT_PKGCONFIG ?= $(CORE7_ROOT)/toolchain/x86_64-linux-musl/lib/pkgconfig

CMAKE_FLAGS = \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_C_COMPILER=$(CORE7_CC) \
	-DCMAKE_SYSTEM_NAME=Linux \
	-DCMAKE_SYSTEM_PROCESSOR=x86_64 \
	-DCMAKE_C_FLAGS="-I$(LINUX_BUILD)/usr/include -O2" \
	-DCMAKE_EXE_LINKER_FLAGS="-static" \
	-DIS_MUSL=ON \
	-DSET_TWEAK=OFF \
	-DBUILD_FLASHFETCH=OFF \
	-DBUILD_TESTS=OFF \
	-DENABLE_IMAGE_LOGO=OFF \
	-DENABLE_LUA=OFF \
	-DENABLE_VULKAN=OFF \
	-DENABLE_WAYLAND=OFF \
	-DENABLE_XCB_RANDR=OFF \
	-DENABLE_XRANDR=OFF \
	-DENABLE_DRM=OFF \
	-DENABLE_VADRM=OFF \
	-DENABLE_VAX11=OFF \
	-DENABLE_VDPAU=OFF \
	-DENABLE_GIO=OFF \
	-DENABLE_DCONF=OFF \
	-DENABLE_EET=OFF \
	-DENABLE_DBUS=OFF \
	-DENABLE_SQLITE3=OFF \
	-DENABLE_RPM=OFF \
	-DENABLE_EGL=OFF \
	-DENABLE_GLX=OFF \
	-DENABLE_OPENCL=OFF \
	-DENABLE_FREETYPE=OFF \
	-DENABLE_ELF=OFF \
	-DENABLE_ZLIB=OFF \
	-DENABLE_LIBZFS=OFF \
	-DENABLE_WORDEXP=OFF \
	-DENABLE_LTO=OFF \
	-DPACKAGES_REMOVE_DISABLED=ON

.PHONY: all source headers configure check install clean

all: source $(BUILD)/fastfetch

source:
	@test -f $(MASTERDIR)/CMakeLists.txt || { \
		echo "$(PORTNAME): missing source (run scripts/sync-fastfetch.sh)" >&2; \
		exit 1; \
	}
	@test -f $(LINUX_SRC)/Makefile || { \
		echo "$(PORTNAME): missing Linux source (run scripts/sync-linux.sh)" >&2; \
		exit 1; \
	}

$(BUILD)/.headers:
	@test -f $(MASTERDIR)/CMakeLists.txt || { \
		echo "$(PORTNAME): missing source (run scripts/sync-fastfetch.sh)" >&2; \
		exit 1; \
	}
	@test -f $(LINUX_SRC)/Makefile || { \
		echo "$(PORTNAME): missing Linux source (run scripts/sync-linux.sh)" >&2; \
		exit 1; \
	}
	@mkdir -p $(BUILD) $(LINUX_BUILD)
	$(MAKE) -s -C $(LINUX_SRC) O=$(LINUX_BUILD) headers
	@test -f $(LINUX_BUILD)/usr/include/linux/version.h || { \
		echo "$(PORTNAME): Linux UAPI headers were not generated" >&2; \
		exit 1; \
	}
	@touch $@

headers: $(BUILD)/.headers

$(BUILD)/Makefile: $(BUILD)/.headers $(MASTERDIR)/CMakeLists.txt
	PKG_CONFIG_LIBDIR=$(SYSROOT_PKGCONFIG) \
		cmake -S $(MASTERDIR) -B $(BUILD) -G "Unix Makefiles" $(CMAKE_FLAGS)

$(BUILD)/fastfetch: $(BUILD)/Makefile
	cmake --build $(BUILD) --parallel $(JOBS)

check: all
	@sh $(CURDIR)/test.sh $(abspath $(BUILD)/fastfetch)

install: all
	install -d $(DESTDIR)/usr/bin
	install -m 0755 $(BUILD)/fastfetch $(DESTDIR)/usr/bin/fastfetch
	install -d $(DESTDIR)/root/.config/fastfetch
	install -m 0644 $(CURDIR)/files/config.jsonc \
		$(DESTDIR)/root/.config/fastfetch/config.jsonc
	install -m 0644 $(CURDIR)/files/core7.txt \
		$(DESTDIR)/root/.config/fastfetch/core7.txt
	install -d $(DESTDIR)/etc/skel/.config/fastfetch
	install -m 0644 $(CURDIR)/files/config.jsonc \
		$(DESTDIR)/etc/skel/.config/fastfetch/config.jsonc
	install -m 0644 $(CURDIR)/files/core7.txt \
		$(DESTDIR)/etc/skel/.config/fastfetch/core7.txt

clean:
	rm -rf $(BUILD)
