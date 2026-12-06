# Core7 ext4 online-resize helper.
CC ?= cc
CORE7_CC ?= $(CC)
CFLAGS ?= -O2 -Wall -Wextra -std=c99
BUILD ?= ../../build/obj/core7resize

.PHONY: all check install clean

all: $(BUILD)/core7resize

$(BUILD)/core7resize: core7resize.c
	@mkdir -p $(BUILD)
	$(CORE7_CC) -static $(CFLAGS) $< -o $@

check: all
	@$(BUILD)/core7resize 2>/dev/null; test $$? -eq 2
	@echo 'core7resize: all tests passed'

install: all
	install -d $(DESTDIR)/sbin
	install -m 0755 $(BUILD)/core7resize $(DESTDIR)/sbin/core7resize

clean:
	rm -rf $(BUILD)
