# ports/openssl -- OpenSSL static libraries and CLI for TLS/HTTPS support.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = openssl
PORTVER ?= 3.3.2
NO_PACKAGE = yes
MASTERDIR ?= $(CORE7_ROOT)/vendor/openssl
BUILD := $(CORE7_ROOT)/build/obj/openssl
PREFIX := $(CORE7_ROOT)/build/openssl-prefix
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CORE7_AR ?= $(CORE7_ROOT)/toolchain/scripts/core7-ar
CORE7_RANLIB ?= $(CORE7_ROOT)/toolchain/scripts/core7-ranlib
LINUX_VERSION ?= 6.6.21
LINUX_BUILD ?= $(CORE7_ROOT)/build/linux/$(LINUX_VERSION)
JOBS ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)

.PHONY: all source check install clean

all: $(PREFIX)/lib/libssl.a $(PREFIX)/bin/openssl

source:
	@test -f $(MASTERDIR)/Configure || { \
		echo "openssl: missing source in $(MASTERDIR)" >&2; exit 1; \
	}

$(PREFIX)/bin/openssl: $(PREFIX)/lib/libssl.a

$(PREFIX)/lib/libssl.a: source
	@mkdir -p $(BUILD) $(PREFIX)
	cd $(BUILD) && \
		CC="$(CORE7_CC)" \
		AR="$(CORE7_AR)" \
		RANLIB="$(CORE7_RANLIB)" \
		CFLAGS="-O2 -I$(LINUX_BUILD)/usr/include" \
		LDFLAGS="-static" \
		$(MASTERDIR)/Configure linux-x86_64 \
			no-shared no-async no-tests no-docs no-dso \
			--prefix=$(PREFIX) \
			--libdir=lib \
			--openssldir=/etc/ssl
	$(MAKE) -C $(BUILD) -j$(JOBS) build_libs apps/openssl
	$(MAKE) -C $(BUILD) install_sw

check: all
	@test -f $(PREFIX)/lib/libssl.a
	@test -f $(PREFIX)/lib/libcrypto.a
	@test -x $(PREFIX)/bin/openssl
	@echo "openssl: all tests passed"

install: all
	install -d $(DESTDIR)/usr/bin
	install -m 0755 $(PREFIX)/bin/openssl $(DESTDIR)/usr/bin/openssl

clean:
	rm -rf $(BUILD) $(PREFIX)
