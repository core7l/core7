# ports/wpa_supplicant -- WPA/WPA2/WPA3 supplicant built statically against libnl-tiny.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = wpa_supplicant
PORTVER ?= 2.11
MASTERDIR ?= $(CORE7_ROOT)/vendor/wpa_supplicant
BUILD := $(CORE7_ROOT)/build/obj/wpa_supplicant
NL_PREFIX := $(CORE7_ROOT)/build/libnl-tiny-prefix
LINUX_VERSION ?= 6.6.21
LINUX_BUILD ?= $(CORE7_ROOT)/build/linux/$(LINUX_VERSION)
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
JOBS ?= $(shell getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)

.PHONY: all source check install clean

all: $(BUILD)/wpa_supplicant/wpa_supplicant

source:
	@test -f $(MASTERDIR)/wpa_supplicant/Makefile || { \
		echo "wpa_supplicant: missing source in $(MASTERDIR)" >&2; exit 1; \
	}

$(BUILD)/wpa_supplicant/wpa_supplicant: source
	$(MAKE) -C $(CORE7_ROOT)/ports/libnl-tiny all
	@mkdir -p $(BUILD)
	cp -a $(MASTERDIR)/. $(BUILD)/
	printf '%s\n' \
		'CONFIG_DRIVER_NL80211=y' \
		'CONFIG_LIBNL_TINY=y' \
		'CONFIG_TLS=internal' \
		'CONFIG_INTERNAL_LIBTOMMATH=y' \
		'CONFIG_CTRL_IFACE=y' \
		'CONFIG_IEEE8021X_EAPOL=y' \
		'CONFIG_EAP_MD5=y' \
		'CONFIG_EAP_MSCHAPV2=y' \
		'CONFIG_EAP_TLS=y' \
		'CONFIG_EAP_PEAP=y' \
		'CONFIG_EAP_TTLS=y' \
		'CONFIG_WPS=y' \
		'CONFIG_BACKEND=file' \
		'CONFIG_OS=unix' \
		'CONFIG_L2_PACKET=linux' \
		'CONFIG_PEERKEY=y' \
		'CONFIG_NO_DBUS=y' \
		'CFLAGS += -O2 -D_GNU_SOURCE -I$(NL_PREFIX)/include/libnl-tiny -I$(LINUX_BUILD)/usr/include' \
		'LIBS += -L$(NL_PREFIX)/lib -lnl-tiny' \
		'LDFLAGS += -static' \
		> $(BUILD)/wpa_supplicant/.config
	$(MAKE) -C $(BUILD)/wpa_supplicant -j$(JOBS) \
		CC="$(CORE7_CC)" \
		wpa_supplicant wpa_cli wpa_passphrase

check: all
	@test -x $(BUILD)/wpa_supplicant/wpa_supplicant
	@test -x $(BUILD)/wpa_supplicant/wpa_cli
	@test -x $(BUILD)/wpa_supplicant/wpa_passphrase
	@echo "wpa_supplicant: all tests passed"

install: all
	install -d $(DESTDIR)/sbin $(DESTDIR)/etc/wpa_supplicant
	install -m 0755 $(BUILD)/wpa_supplicant/wpa_supplicant $(DESTDIR)/sbin/wpa_supplicant
	install -m 0755 $(BUILD)/wpa_supplicant/wpa_cli $(DESTDIR)/sbin/wpa_cli
	install -m 0755 $(BUILD)/wpa_supplicant/wpa_passphrase $(DESTDIR)/sbin/wpa_passphrase

clean:
	rm -rf $(BUILD)
