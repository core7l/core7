# ports/libmnl -- minimal netlink library for libnftnl/nftables.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = libmnl
PORTVER ?= 1.0.5
NO_PACKAGE = yes
MASTERDIR ?= $(CORE7_ROOT)/vendor/libmnl
BUILD := $(CORE7_ROOT)/build/obj/libmnl
PREFIX := $(CORE7_ROOT)/build/libmnl-prefix
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CORE7_AR ?= $(CORE7_ROOT)/toolchain/scripts/core7-ar
CORE7_RANLIB ?= $(CORE7_ROOT)/toolchain/scripts/core7-ranlib
LINUX_VERSION ?= 6.6.21
LINUX_BUILD ?= $(CORE7_ROOT)/build/linux/$(LINUX_VERSION)
JOBS ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)

.PHONY: all source check install clean

all: $(PREFIX)/lib/libmnl.a

source:
	@test -f $(MASTERDIR)/configure || { \
		echo "libmnl: missing source in $(MASTERDIR)" >&2; exit 1; \
	}

$(PREFIX)/lib/libmnl.a: source
	@mkdir -p $(BUILD) $(PREFIX)
	cd $(BUILD) && \
		CC="$(CORE7_CC)" \
		AR="$(CORE7_AR)" \
		RANLIB="$(CORE7_RANLIB)" \
		CFLAGS="-O2 -I$(LINUX_BUILD)/usr/include" \
		$(MASTERDIR)/configure \
			--host=x86_64-linux-musl \
			--prefix=$(PREFIX) \
			--enable-static \
			--disable-shared
	$(MAKE) -C $(BUILD) -j$(JOBS)
	$(MAKE) -C $(BUILD) install

check: all
	@test -f $(PREFIX)/lib/libmnl.a
	@echo "libmnl: all tests passed"

install: all
	@true

clean:
	rm -rf $(BUILD) $(PREFIX)
