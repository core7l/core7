CORE7_ROOT ?= ../..
CC ?= cc
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CFLAGS ?= -O2 -Wall -Wextra -std=c99

HOST_BUILD ?= $(CORE7_ROOT)/build/host
TARGET_BUILD ?= $(CORE7_ROOT)/build/obj/cpm
HOST_PROG := $(HOST_BUILD)/cpm
TARGET_PROG := $(TARGET_BUILD)/cpm
SOURCE := $(CURDIR)/cpm.c

.PHONY: all host target check install clean

all: host target

host: $(HOST_PROG)

target: $(TARGET_PROG)

$(HOST_PROG): $(SOURCE)
	@mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -Werror -fno-common $< -o $@

$(TARGET_PROG): $(SOURCE)
	@mkdir -p $(dir $@)
	$(CORE7_CC) -static $(CFLAGS) $< -o $@

check: host target
	@$(CURDIR)/test.sh $(HOST_PROG)

install: target
	install -d $(DESTDIR)/usr/bin
	install -m 0755 $(TARGET_PROG) $(DESTDIR)/usr/bin/cpm

clean:
	rm -rf $(HOST_PROG) $(TARGET_PROG)
