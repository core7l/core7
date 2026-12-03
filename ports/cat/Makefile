# ports/cat -- OpenBSD cat(1)
#
# The upstream source is vendored under vendor/openbsd/7.6/bin/cat by
# scripts/sync-openbsd.sh.  No patches are required: cat(1) only needs
# pledge(2) and getprogname(3), both supplied by libbsdcompat.a.

CORE7_ROOT ?= ../..
PORTNAME = cat
VENDORPATH = bin/cat

include $(CORE7_ROOT)/mk/port.mk
