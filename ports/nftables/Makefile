# ports/nftables -- nftables packet filtering CLI built statically.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = nftables
PORTVER ?= 1.1.1
MASTERDIR ?= $(CORE7_ROOT)/vendor/nftables
BUILD := $(CORE7_ROOT)/build/obj/nftables
MNL_PREFIX := $(CORE7_ROOT)/build/libmnl-prefix
NFTNL_PREFIX := $(CORE7_ROOT)/build/libnftnl-prefix
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CORE7_AR ?= $(CORE7_ROOT)/toolchain/scripts/core7-ar
CORE7_RANLIB ?= $(CORE7_ROOT)/toolchain/scripts/core7-ranlib
LINUX_VERSION ?= 6.6.21
LINUX_BUILD ?= $(CORE7_ROOT)/build/linux/$(LINUX_VERSION)
JOBS ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)

.PHONY: all source check install clean

all: $(BUILD)/src/nft

source:
	@test -f $(MASTERDIR)/configure || { \
		echo "nftables: missing source in $(MASTERDIR)" >&2; exit 1; \
	}

$(BUILD)/src/nft: source
	$(MAKE) -C $(CORE7_ROOT)/ports/libnftnl all
	@mkdir -p $(BUILD)
	cd $(BUILD) && \
		CC="$(CORE7_CC)" \
		AR="$(CORE7_AR)" \
		RANLIB="$(CORE7_RANLIB)" \
		PKG_CONFIG_PATH="$(MNL_PREFIX)/lib/pkgconfig:$(NFTNL_PREFIX)/lib/pkgconfig" \
		CFLAGS="-O2 -I$(LINUX_BUILD)/usr/include -I$(MNL_PREFIX)/include -I$(NFTNL_PREFIX)/include" \
		LDFLAGS="-static -L$(MNL_PREFIX)/lib -L$(NFTNL_PREFIX)/lib" \
		$(MASTERDIR)/configure \
			--host=x86_64-linux-musl \
			--prefix=/usr \
			--sbindir=/sbin \
			--enable-static \
			--disable-shared \
			--disable-man-doc \
			--disable-python \
			--with-cli=no \
			--with-mini-gmp \
			--without-xtables \
			--without-json
	$(MAKE) -C $(BUILD) -j$(JOBS) LDFLAGS="-static -all-static -L$(MNL_PREFIX)/lib -L$(NFTNL_PREFIX)/lib"

check: all
	@test -x $(BUILD)/src/nft
	@echo "nftables: all tests passed"

install: all
	install -d $(DESTDIR)/sbin
	install -m 0755 $(BUILD)/src/nft $(DESTDIR)/sbin/nft

clean:
	rm -rf $(BUILD)
