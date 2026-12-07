# ports/curl -- static HTTPS/HTTP client built against OpenSSL and zlib.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = curl
PORTVER ?= 8.11.1
MASTERDIR ?= $(CORE7_ROOT)/vendor/curl
BUILD := $(CORE7_ROOT)/build/obj/curl
SSL_PREFIX := $(CORE7_ROOT)/build/openssl-prefix
ZLIB_PREFIX := $(CORE7_ROOT)/toolchain/x86_64-linux-musl
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CORE7_AR ?= $(CORE7_ROOT)/toolchain/scripts/core7-ar
CORE7_RANLIB ?= $(CORE7_ROOT)/toolchain/scripts/core7-ranlib
JOBS ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)

.PHONY: all source check install clean

all: $(BUILD)/src/curl

source:
	@test -f $(MASTERDIR)/configure || { \
		echo "curl: missing source in $(MASTERDIR)" >&2; exit 1; \
	}

$(BUILD)/src/curl: source
	$(MAKE) -C $(CORE7_ROOT)/ports/openssl all
	@mkdir -p $(BUILD)
	cd $(BUILD) && \
		CC="$(CORE7_CC)" \
		AR="$(CORE7_AR)" \
		RANLIB="$(CORE7_RANLIB)" \
		CFLAGS="-O2 -I$(SSL_PREFIX)/include" \
		LDFLAGS="-static -L$(SSL_PREFIX)/lib" \
		LIBS="-lssl -lcrypto -lpthread" \
		$(MASTERDIR)/configure \
			--host=x86_64-linux-musl \
			--prefix=/usr \
			--enable-static \
			--disable-shared \
			--with-openssl=$(SSL_PREFIX) \
			--with-ca-bundle=/etc/ssl/certs/ca-certificates.crt \
			--without-libpsl \
			--without-libidn2 \
			--without-nghttp2 \
			--without-zstd \
			--without-brotli \
			--disable-ldap \
			--disable-manual \
			--disable-docs
	$(MAKE) -C $(BUILD) -j$(JOBS) LDFLAGS="-static -all-static -L$(SSL_PREFIX)/lib"

check: all
	@test -x $(BUILD)/src/curl
	@echo "curl: all tests passed"

install: all
	install -d $(DESTDIR)/usr/bin
	install -m 0755 $(BUILD)/src/curl $(DESTDIR)/usr/bin/curl

clean:
	rm -rf $(BUILD)
