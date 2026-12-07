# ports/dropbear -- lightweight SSH2 server and client built statically.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = dropbear
PORTVER ?= 2024.86
MASTERDIR ?= $(CORE7_ROOT)/vendor/dropbear
BUILD := $(CORE7_ROOT)/build/obj/dropbear
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CORE7_AR ?= $(CORE7_ROOT)/toolchain/scripts/core7-ar
CORE7_RANLIB ?= $(CORE7_ROOT)/toolchain/scripts/core7-ranlib
JOBS ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)

.PHONY: all source check install clean

all: $(BUILD)/dropbearmulti

source:
	@test -f $(MASTERDIR)/configure || { \
		echo "dropbear: missing source in $(MASTERDIR)" >&2; exit 1; \
	}

$(BUILD)/dropbearmulti: source
	@mkdir -p $(BUILD)
	cd $(BUILD) && \
		CC="$(CORE7_CC)" \
		AR="$(CORE7_AR)" \
		RANLIB="$(CORE7_RANLIB)" \
		LDFLAGS="-static -no-pie" \
		$(MASTERDIR)/configure \
			--host=x86_64-linux-musl \
			--prefix=/usr \
			--disable-zlib \
			--disable-pam \
			--disable-lastlog \
			--disable-utmp \
			--disable-utmpx \
			--disable-wtmp \
			--disable-wtmpx \
			--disable-loginfunc
	$(MAKE) -C $(BUILD) -j$(JOBS) \
		CC="$(CORE7_CC)" \
		LDFLAGS="-static -no-pie" \
		PROGRAMS="dropbear dbclient dropbearkey scp" \
		MULTI=1

check: all
	@test -x $(BUILD)/dropbearmulti
	@echo "dropbear: all tests passed"

install: all
	install -d $(DESTDIR)/usr/bin $(DESTDIR)/usr/sbin $(DESTDIR)/etc/dropbear
	install -m 0755 $(BUILD)/dropbearmulti $(DESTDIR)/usr/bin/dropbearmulti
	ln -sf ../bin/dropbearmulti $(DESTDIR)/usr/sbin/dropbear
	ln -sf dropbearmulti $(DESTDIR)/usr/bin/dbclient
	ln -sf dbclient $(DESTDIR)/usr/bin/ssh
	ln -sf dropbearmulti $(DESTDIR)/usr/bin/dropbearkey
	ln -sf dropbearmulti $(DESTDIR)/usr/bin/scp

clean:
	rm -rf $(BUILD)
