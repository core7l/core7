# ports/alsa-utils -- ALSA CLI tools (aplay, arecord, amixer, alsactl).

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = alsa-utils
PORTVER ?= 1.2.13
MASTERDIR ?= $(CORE7_ROOT)/vendor/alsa-utils
BUILD := $(CORE7_ROOT)/build/obj/alsa-utils
ALSA_PREFIX := $(CORE7_ROOT)/build/alsa-lib-prefix
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CORE7_AR ?= $(CORE7_ROOT)/toolchain/scripts/core7-ar
CORE7_RANLIB ?= $(CORE7_ROOT)/toolchain/scripts/core7-ranlib
LINUX_VERSION ?= 6.6.21
LINUX_BUILD ?= $(CORE7_ROOT)/build/linux/$(LINUX_VERSION)
JOBS ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)

.PHONY: all source check install clean

all: $(BUILD)/aplay/aplay

source:
	@test -f $(MASTERDIR)/configure || { \
		echo "alsa-utils: missing source in $(MASTERDIR)" >&2; exit 1; \
	}

$(BUILD)/aplay/aplay: source
	$(MAKE) -C $(CORE7_ROOT)/ports/alsa-lib all
	@mkdir -p $(BUILD)
	cd $(BUILD) && \
		CC="$(CORE7_CC)" \
		AR="$(CORE7_AR)" \
		RANLIB="$(CORE7_RANLIB)" \
		PKG_CONFIG_PATH="$(ALSA_PREFIX)/usr/lib/pkgconfig" \
		CFLAGS="-O2 -I$(LINUX_BUILD)/usr/include -I$(ALSA_PREFIX)/usr/include" \
		LDFLAGS="-static -L$(ALSA_PREFIX)/usr/lib" \
		LIBS="-lasound -lm -lpthread" \
		$(MASTERDIR)/configure \
			--host=x86_64-linux-musl \
			--prefix=/usr \
			--with-alsa-inc-prefix=$(ALSA_PREFIX)/usr/include \
			--with-alsa-prefix=$(ALSA_PREFIX)/usr/lib \
			--disable-alsamixer \
			--disable-alsaconf \
			--disable-bat \
			--disable-nls \
			--disable-xmlto \
			--disable-rst2man \
			--without-udev
	$(MAKE) -C $(BUILD) -j$(JOBS) LDFLAGS="-static -all-static -L$(ALSA_PREFIX)/usr/lib"

check: all
	@test -x $(BUILD)/aplay/aplay
	@test -x $(BUILD)/amixer/amixer
	@echo "alsa-utils: all tests passed"

install: all
	$(MAKE) -C $(CORE7_ROOT)/ports/alsa-lib install DESTDIR=$(DESTDIR)
	install -d $(DESTDIR)/usr/bin $(DESTDIR)/usr/sbin
	install -m 0755 $(BUILD)/aplay/aplay $(DESTDIR)/usr/bin/aplay
	ln -sf aplay $(DESTDIR)/usr/bin/arecord
	install -m 0755 $(BUILD)/amixer/amixer $(DESTDIR)/usr/bin/amixer
	install -m 0755 $(BUILD)/alsactl/alsactl $(DESTDIR)/usr/sbin/alsactl

clean:
	rm -rf $(BUILD)
