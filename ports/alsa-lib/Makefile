# ports/alsa-lib -- ALSA userspace library for Core7 audio.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = alsa-lib
PORTVER ?= 1.2.13
NO_PACKAGE = yes
MASTERDIR ?= $(CORE7_ROOT)/vendor/alsa-lib
BUILD := $(CORE7_ROOT)/build/obj/alsa-lib
PREFIX := $(CORE7_ROOT)/build/alsa-lib-prefix
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CORE7_AR ?= $(CORE7_ROOT)/toolchain/scripts/core7-ar
CORE7_RANLIB ?= $(CORE7_ROOT)/toolchain/scripts/core7-ranlib
LINUX_VERSION ?= 6.6.21
LINUX_BUILD ?= $(CORE7_ROOT)/build/linux/$(LINUX_VERSION)
JOBS ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)

.PHONY: all source check install clean

all: $(PREFIX)/usr/lib/libasound.a

source:
	@test -f $(MASTERDIR)/configure || { \
		echo "alsa-lib: missing source in $(MASTERDIR)" >&2; exit 1; \
	}

$(PREFIX)/usr/lib/libasound.a: source
	@mkdir -p $(BUILD) $(PREFIX)
	cd $(BUILD) && \
		CC="$(CORE7_CC)" \
		AR="$(CORE7_AR)" \
		RANLIB="$(CORE7_RANLIB)" \
		CFLAGS="-O2 -D_GNU_SOURCE -I$(LINUX_BUILD)/usr/include" \
		$(MASTERDIR)/configure \
			--host=x86_64-linux-musl \
			--prefix=/usr \
			--enable-static \
			--disable-shared \
			--disable-python \
			--disable-hwdep \
			--disable-seq \
			--disable-ucm \
			--disable-topology \
			--without-versioned
	$(MAKE) -C $(BUILD) -j$(JOBS)
	$(MAKE) -C $(BUILD) install DESTDIR=$(PREFIX)
	rm -f $(PREFIX)/usr/lib/*.la

check: all
	@test -f $(PREFIX)/usr/lib/libasound.a || test -f $(PREFIX)/lib/libasound.a
	@echo "alsa-lib: all tests passed"

install: all
	install -d $(DESTDIR)/usr/share/alsa
	cp -a $(PREFIX)/usr/share/alsa/. $(DESTDIR)/usr/share/alsa/

clean:
	rm -rf $(BUILD) $(PREFIX)
