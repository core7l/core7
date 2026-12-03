# ports/openbsd-installer -- upstream OpenBSD bsd.rd installer scripts.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = openbsd-installer
NO_PACKAGE = yes
OPENBSD_COMMIT ?= f41179a5d9c0e5057fe52ec6e7b5c06ddfb2b30d
MASTERDIR := $(CORE7_ROOT)/vendor/openbsd-installer/$(OPENBSD_COMMIT)

.PHONY: all source check install clean

all: source

source:
	test -f $(MASTERDIR)/install.sub || { \
		echo "openbsd-installer: missing source (run scripts/sync-openbsd-installer.sh)" >&2; exit 1; \
	}

check: source
	$(CORE7_ROOT)/build/obj/ksh/ksh -n $(MASTERDIR)/install.sub
	$(CORE7_ROOT)/build/obj/ksh/ksh -n $(MASTERDIR)/install.md
	$(CORE7_ROOT)/build/obj/ksh/ksh -n $(MASTERDIR)/dot.profile
	@echo "openbsd-installer: upstream scripts pass ksh syntax check"

install: source
	install -d $(DESTDIR)/sbin $(DESTDIR)/etc
	install -m 0755 $(MASTERDIR)/install.sub $(DESTDIR)/sbin/install
	ln -sf install $(DESTDIR)/sbin/upgrade
	ln -sf install $(DESTDIR)/sbin/autoinstall
	install -m 0644 $(MASTERDIR)/install.md $(DESTDIR)/sbin/install.md
	install -m 0644 $(MASTERDIR)/dot.profile $(DESTDIR)/etc/openbsd-installer.profile

clean:
	:
