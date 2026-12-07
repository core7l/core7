# ports/toybox -- upstream Linux utility multicall binary.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = toybox
# toybox installs one multicall binary plus symlinks; cpm archives preserve
# regular files only, so the base image carries toybox directly.
NO_PACKAGE = yes
TOYBOX_VERSION ?= 0.8.12
MASTERDIR := $(CORE7_ROOT)/vendor/toybox/$(TOYBOX_VERSION)
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
KERNEL_HEADERS ?= $(firstword $(wildcard /usr/src/kernel-headers-*/))
KERNEL_COMPAT_HEADERS ?= $(firstword $(wildcard $(CORE7_ROOT)/../nux9/drivers/include))
BUILD_CFLAGS ?= -O2 -Wall -Wextra \
	-I$(KERNEL_HEADERS)/include/uapi \
	-I$(KERNEL_HEADERS)/arch/x86/include/uapi \
	-I$(KERNEL_HEADERS)/arch/x86/include \
	-I$(KERNEL_COMPAT_HEADERS)

.PHONY: all source configure check install clean

all: $(MASTERDIR)/toybox

source:
	test -f $(MASTERDIR)/Makefile || { \
		echo "toybox: missing source (run scripts/sync-toybox.sh)" >&2; exit 1; \
	}
	test -f $(KERNEL_HEADERS)/include/uapi/linux/fs.h || { \
		echo "toybox: Linux UAPI headers are missing (set KERNEL_HEADERS)" >&2; exit 1; \
	}
	test -f $(KERNEL_COMPAT_HEADERS)/asm/types.h || { \
		echo "toybox: asm compatibility headers are missing (set KERNEL_COMPAT_HEADERS)" >&2; exit 1; \
	}

configure: source
	$(MAKE) -C $(MASTERDIR) HOSTCC=cc defconfig
	$(CURDIR)/config.sh $(MASTERDIR)

$(MASTERDIR)/toybox: configure
	$(MAKE) -C $(MASTERDIR) \
		CC="$(CORE7_CC)" HOSTCC=cc \
		CFLAGS="$(BUILD_CFLAGS)" LDFLAGS="-static"

check: all
	@$(CURDIR)/test.sh $(MASTERDIR)/toybox

install: all
	install -d $(DESTDIR)/bin $(DESTDIR)/sbin
	install -m 4755 $(MASTERDIR)/toybox $(DESTDIR)/bin/toybox
	@for name in cp dd df dhcp dmesg fdisk find grep ifconfig ls mount mv \
		partprobe rm route sed stat tar timeout umount \
		uname poweroff reboot halt ps free date uptime top \
		login su getty passwd useradd userdel groupadd chroot killall mktemp chmod chown chgrp du cpio clear od \
		md5sum sha1sum base64 netstat ping wget nc gunzip zcat \
		head tail cut sort uniq wc tee xargs sha256sum sha512sum \
		cmp basename dirname which \
		insmod lsmod readlink realpath ping6 sysctl sntp; do \
		ln -sf toybox $(DESTDIR)/bin/$$name 2>/dev/null || \
		ln -sf ../bin/toybox $(DESTDIR)/sbin/$$name; \
	done

clean:
	$(MAKE) -C $(MASTERDIR) clean || true
	rm -f $(MASTERDIR)/toybox $(MASTERDIR)/.config
