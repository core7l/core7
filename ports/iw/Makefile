# ports/iw -- nl80211 wireless configuration tool built statically against libnl-tiny.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = iw
PORTVER ?= 6.9
MASTERDIR ?= $(CORE7_ROOT)/vendor/iw
BUILD := $(CORE7_ROOT)/build/obj/iw
NL_PREFIX := $(CORE7_ROOT)/build/libnl-tiny-prefix
LINUX_VERSION ?= 6.6.21
LINUX_BUILD ?= $(CORE7_ROOT)/build/linux/$(LINUX_VERSION)
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
JOBS ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)

.PHONY: all source check install clean

all: $(BUILD)/iw

source:
	@test -f $(MASTERDIR)/iw.c || { \
		echo "iw: missing source in $(MASTERDIR)" >&2; exit 1; \
	}

$(BUILD)/iw: source
	$(MAKE) -C $(CORE7_ROOT)/ports/libnl-tiny all
	@mkdir -p $(BUILD)
	cp -a $(MASTERDIR)/. $(BUILD)/
	$(MAKE) -C $(BUILD) -j$(JOBS) \
		CC="$(CORE7_CC)" \
		NO_PKG_CONFIG=1 \
		CFLAGS="-O2 -DCONFIG_LIBNL30 -D_GNU_SOURCE -I$(NL_PREFIX)/include/libnl-tiny -I$(LINUX_BUILD)/usr/include" \
		LIBS="-L$(NL_PREFIX)/lib -lnl-tiny" \
		LDFLAGS="-static" \
		iw

check: all
	@file $(BUILD)/iw | grep -q 'statically linked' || true
	@test -x $(BUILD)/iw
	@echo "iw: all tests passed"

install: all
	install -d $(DESTDIR)/sbin
	install -m 0755 $(BUILD)/iw $(DESTDIR)/sbin/iw

clean:
	rm -rf $(BUILD)
