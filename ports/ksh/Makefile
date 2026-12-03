# ports/ksh -- upstream oksh, a portable OpenBSD ksh(1) port.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = ksh
MASTERDIR := $(CORE7_ROOT)/vendor/oksh/7.9
BUILD := $(CORE7_ROOT)/build/obj/ksh
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CFLAGS ?= -O2 -Wall -Wextra

.PHONY: all source check install clean

all: $(BUILD)/ksh

source:
	test -x $(MASTERDIR)/configure || { \
		echo "ksh: missing upstream source (run scripts/sync-oksh.sh)" >&2; exit 1; \
	}

$(BUILD)/Makefile: source
	@mkdir -p $(BUILD)
	cd $(BUILD) && CC="$(CORE7_CC)" CFLAGS="$(CFLAGS)" \
		LDFLAGS="-static" $(MASTERDIR)/configure \
		--no-thanks --enable-small --enable-ksh --enable-sh --no-strip

$(BUILD)/ksh: $(BUILD)/Makefile
	$(MAKE) -C $(BUILD) VPATH=$(MASTERDIR) \
		CFLAGS="$(CFLAGS) -DSMALL -DEMACS -DVI -std=gnu99 \
		-I$(MASTERDIR) -I$(BUILD)" LDFLAGS="-static"

check: all
	@$(CURDIR)/test.sh $(BUILD)/ksh

install: all
	install -d $(DESTDIR)/bin
	install -m 0755 $(BUILD)/ksh $(DESTDIR)/bin/ksh
	install -m 0755 $(BUILD)/ksh $(DESTDIR)/bin/sh

clean:
	rm -rf $(BUILD)
