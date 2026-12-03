# ports/core7part -- GPT partitioner reused from the local nux9 project.

CORE7_ROOT ?= $(abspath ../..)
PORTNAME = core7part
BUILD = $(CORE7_ROOT)/build/obj/$(PORTNAME)
CORE7_CC ?= $(CORE7_ROOT)/toolchain/scripts/core7-cc
CFLAGS ?= -O2 -Wall -Wextra -std=c99

.PHONY: all source check install clean

all: $(BUILD)/core7part

source:
	test -f $(CURDIR)/core7part.c

$(BUILD)/core7part: source
	@mkdir -p $(BUILD)
	$(CORE7_CC) -static $(CFLAGS) $(CURDIR)/core7part.c -o $@

check: all
	@$(CURDIR)/test.sh $(BUILD)/core7part

install: all
	install -d $(DESTDIR)/sbin
	install -m 0755 $(BUILD)/core7part $(DESTDIR)/sbin/core7part

clean:
	rm -rf $(BUILD)
