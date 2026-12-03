# Shared build rules for core7 ports.
#
# A port's Makefile sets PORTNAME and VENDORPATH and includes this file:
#
#   CORE7_ROOT ?= ../..
#   PORTNAME = cat
#   VENDORPATH = bin/cat
#   include $(CORE7_ROOT)/mk/port.mk
#
# Optional variables: SRCS, PROG, BINDIR, CPPFLAGS, CFLAGS, LDFLAGS,
# LDLIBS.  Sources are read from vendor/openbsd/$(PORTVER)/$(VENDORPATH).

CORE7_ROOT ?= $(abspath ../..)
PORTVER ?= 7.6
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CC := $(CORE7_CC)

PORTNAME ?= $(notdir $(CURDIR))
VENDORPATH ?= bin/$(PORTNAME)
MASTERDIR ?= $(CORE7_ROOT)/vendor/openbsd/$(PORTVER)/$(VENDORPATH)
BINDIR ?= bin

BUILD ?= $(CORE7_ROOT)/build/obj/$(PORTNAME)
PROG ?= $(BUILD)/$(PORTNAME)
SRCS ?= $(PORTNAME).c
OBJS := $(addprefix $(BUILD)/,$(SRCS:.c=.o))

LIB := $(CORE7_ROOT)/build/libbsdcompat.a

CPPFLAGS += -I$(CORE7_ROOT)/compat/include \
	-include $(CORE7_ROOT)/compat/include/bsd_compat.h
CFLAGS ?= -O2 -Wall -Wextra -fno-strict-aliasing
LDFLAGS ?= -static
LDLIBS += $(LIB)

.PHONY: all check install clean source

all: $(PROG)

source:
	@for s in $(SRCS); do \
		test -f $(MASTERDIR)/$$s || { \
			echo "$(PORTNAME): missing vendor source $$s" >&2; \
			exit 1; \
		}; \
	done

$(LIB):
	$(MAKE) -C $(CORE7_ROOT)/compat

$(BUILD)/%.o: $(MASTERDIR)/%.c
	@mkdir -p $(dir $@)
	$(CC) $(CPPFLAGS) $(CFLAGS) -c $< -o $@

$(PROG): $(OBJS) $(LIB)
	$(CC) $(LDFLAGS) $(OBJS) $(LDLIBS) -o $@

check: $(PROG)
	@if [ -f $(CURDIR)/test.sh ]; then \
		sh $(CURDIR)/test.sh $(abspath $(PROG)); \
	else \
		echo "$(PORTNAME): no test.sh"; \
	fi

install: $(PROG)
	install -d $(DESTDIR)/$(BINDIR)
	install -m 0755 $(PROG) $(DESTDIR)/$(BINDIR)/$(PORTNAME)

clean:
	rm -rf $(BUILD)
