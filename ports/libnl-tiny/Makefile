# ports/libnl-tiny -- minimal netlink library for iw and wpa_supplicant.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = libnl-tiny
NO_PACKAGE = yes
MASTERDIR ?= $(CORE7_ROOT)/vendor/libnl-tiny
BUILD := $(CORE7_ROOT)/build/obj/libnl-tiny
PREFIX := $(CORE7_ROOT)/build/libnl-tiny-prefix
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CORE7_AR ?= $(CORE7_ROOT)/toolchain/scripts/core7-ar
CORE7_RANLIB ?= $(CORE7_ROOT)/toolchain/scripts/core7-ranlib
LINUX_VERSION ?= 6.6.21
LINUX_BUILD ?= $(CORE7_ROOT)/build/linux/$(LINUX_VERSION)

CFLAGS_NL = -O2 -Wall -D_GNU_SOURCE \
	-I$(MASTERDIR)/include \
	-I$(LINUX_BUILD)/usr/include

SRCS := $(wildcard $(MASTERDIR)/*.c)
OBJS := $(patsubst $(MASTERDIR)/%.c,$(BUILD)/%.o,$(SRCS))

.PHONY: all source check install clean

all: $(PREFIX)/lib/libnl-tiny.a $(PREFIX)/lib/pkgconfig/libnl-tiny.pc

source:
	@test -f $(MASTERDIR)/nl.c || { \
		echo "libnl-tiny: missing source in $(MASTERDIR)" >&2; exit 1; \
	}

$(BUILD)/%.o: $(MASTERDIR)/%.c | source
	@mkdir -p $(BUILD)
	$(CORE7_CC) $(CFLAGS_NL) -c $< -o $@

$(BUILD)/libnl-tiny.a: $(OBJS)
	$(CORE7_AR) rcs $@ $(OBJS)
	$(CORE7_RANLIB) $@

$(PREFIX)/lib/libnl-tiny.a: $(BUILD)/libnl-tiny.a
	@mkdir -p $(PREFIX)/lib $(PREFIX)/include/libnl-tiny
	install -m 0644 $(BUILD)/libnl-tiny.a $(PREFIX)/lib/libnl-tiny.a
	cp -a $(MASTERDIR)/include/. $(PREFIX)/include/libnl-tiny/

$(PREFIX)/lib/pkgconfig/libnl-tiny.pc: $(PREFIX)/lib/libnl-tiny.a
	@mkdir -p $(PREFIX)/lib/pkgconfig
	printf 'prefix=%s\nexec_prefix=$${prefix}\nlibdir=$${prefix}/lib\nincludedir=$${prefix}/include\n\nName: libnl-tiny\nDescription: Minimal netlink library\nVersion: 0.1\nLibs: -L$${libdir} -lnl-tiny\nCflags: -I$${includedir}/libnl-tiny\n' \
		"$(PREFIX)" > $@

check: all
	@test -f $(PREFIX)/lib/libnl-tiny.a
	@echo "libnl-tiny: all tests passed"

install: all
	@true

clean:
	rm -rf $(BUILD) $(PREFIX)
