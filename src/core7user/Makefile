# Core7 account management helper (passwd/group/shadow editing).
CC ?= cc
CORE7_CC ?= $(CC)
CFLAGS ?= -O2 -Wall -Wextra -std=c99
BUILD ?= ../../build/obj/core7user

.PHONY: all check install clean

all: $(BUILD)/core7user

$(BUILD)/core7user: core7user.c
	@mkdir -p $(BUILD)
	$(CORE7_CC) -static $(CFLAGS) $< -o $@

check: all
	@$(BUILD)/core7user 2>/dev/null; test $$? -eq 2
	@tmp=$$(mktemp -d); \
	 mkdir -p $$tmp/etc; \
	 printf 'root:x:0:0:root:/root:/bin/sh\n' > $$tmp/etc/passwd; \
	 printf 'root:*:19000:0:99999:7:::\n' > $$tmp/etc/shadow; \
	 printf 'root:x:0:\n' > $$tmp/etc/group; \
	 $(BUILD)/core7user --root $$tmp add test >/dev/null; \
	 grep -q '^test:x:1000:1000:' $$tmp/etc/passwd; \
	 $(BUILD)/core7user --root $$tmp add test2 >/dev/null; \
	 grep -q '^test2:x:1001:1001:' $$tmp/etc/passwd; \
	 grep -q '^test:!:' $$tmp/etc/shadow; \
	 grep -q '^test:x:1000:' $$tmp/etc/group; \
	 $(BUILD)/core7user --root $$tmp del test >/dev/null; \
	 ! grep -q '^test:' $$tmp/etc/passwd; \
	 rm -rf $$tmp
	@echo 'core7user: all tests passed'

install: all
	install -d $(DESTDIR)/sbin
	install -m 0755 $(BUILD)/core7user $(DESTDIR)/sbin/core7user

clean:
	rm -rf $(BUILD)
