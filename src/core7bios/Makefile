# Core7 GRUB BIOS boot-chain installer.
CC ?= cc
CORE7_CC ?= $(CC)
CFLAGS ?= -O2 -Wall -Wextra -std=c99
BUILD ?= ../../build/obj/core7bios

.PHONY: all check install clean

all: $(BUILD)/core7bios

$(BUILD)/core7bios: core7bios.c
	@mkdir -p $(BUILD)
	$(CORE7_CC) -static $(CFLAGS) $< -o $@

check: all
	@$(BUILD)/core7bios 2>/dev/null; test $$? -eq 2
	@echo 'core7bios: all tests passed'

install: all
	install -d $(DESTDIR)/sbin
	install -m 0755 $(BUILD)/core7bios $(DESTDIR)/sbin/core7bios

clean:
	rm -rf $(BUILD)
