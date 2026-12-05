# Core7 modutils -- minimal modprobe and depmod for the target rootfs.
CC ?= cc
CORE7_CC ?= $(CC)
CFLAGS ?= -O2 -Wall -Wextra -std=c99
BUILD ?= ../../build/obj/modutils
PROGS = modprobe depmod

.PHONY: all check install clean

all: $(addprefix $(BUILD)/,$(PROGS))

$(BUILD)/%: %.c
	@mkdir -p $(dir $@)
	$(CORE7_CC) -static $(CFLAGS) $< -o $@

check: all
	@$(BUILD)/modprobe -V >/dev/null
	@$(BUILD)/depmod -V >/dev/null
	@echo 'modutils: all tests passed'

install: all
	install -d $(DESTDIR)/sbin
	install -m 0755 $(BUILD)/modprobe $(BUILD)/depmod $(DESTDIR)/sbin

clean:
	rm -rf $(BUILD)
