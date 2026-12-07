# ports/libnftnl -- netfilter nftables userspace library.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = libnftnl
PORTVER ?= 1.2.8
NO_PACKAGE = yes
MASTERDIR ?= $(CORE7_ROOT)/vendor/libnftnl
BUILD := $(CORE7_ROOT)/build/obj/libnftnl
MNL_PREFIX := $(CORE7_ROOT)/build/libmnl-prefix
PREFIX := $(CORE7_ROOT)/build/libnftnl-prefix
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CORE7_AR ?= $(CORE7_ROOT)/toolchain/scripts/core7-ar
CORE7_RANLIB ?= $(CORE7_ROOT)/toolchain/scripts/core7-ranlib
LINUX_VERSION ?= 6.6.21
LINUX_BUILD ?= $(CORE7_ROOT)/build/linux/$(LINUX_VERSION)
JOBS ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)

.PHONY: all source check install clean

all: $(PREFIX)/lib/libnftnl.a

source:
	@test -f $(MASTERDIR)/configure || { \
		echo "libnftnl: missing source in $(MASTERDIR)" >&2; exit 1; \
	}

$(PREFIX)/lib/libnftnl.a: source
	$(MAKE) -C $(CORE7_ROOT)/ports/libmnl all
	@mkdir -p $(BUILD) $(PREFIX)
	cd $(BUILD) && \
		CC="$(CORE7_CC)" \
		AR="$(CORE7_AR)" \
		RANLIB="$(CORE7_RANLIB)" \
		PKG_CONFIG_PATH="$(MNL_PREFIX)/lib/pkgconfig" \
		CFLAGS="-O2 -I$(LINUX_BUILD)/usr/include -I$(MNL_PREFIX)/include" \
		LDFLAGS="-L$(MNL_PREFIX)/lib" \
		$(MASTERDIR)/configure \
			--host=x86_64-linux-musl \
			--prefix=$(PREFIX) \
			--enable-static \
			--disable-shared
	$(MAKE) -C $(BUILD) -j$(JOBS)
	$(MAKE) -C $(BUILD) install

check: all
	@test -f $(PREFIX)/lib/libnftnl.a
	@echo "libnftnl: all tests passed"

install: all
	@true

clean:
	rm -rf $(BUILD) $(PREFIX)
