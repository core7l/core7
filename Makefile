SHELL := /bin/sh

OS_ROOT := $(CURDIR)
CC := $(OS_ROOT)/toolchain/scripts/core7-cc
CFLAGS ?= -O2 -Wall -Wextra
INITRAMFS := $(OS_ROOT)/build/initramfs.img.gz
PORTS := $(notdir $(patsubst %/Makefile,%,$(wildcard $(OS_ROOT)/ports/*/Makefile)))

.PHONY: all check compat ports init initramfs run clean

all: compat initramfs

compat:
	$(MAKE) -C $(OS_ROOT)/compat

ports:
	@for p in $(PORTS); do \
		$(MAKE) -C $(OS_ROOT)/ports/$$p || exit 1; \
	done

check: compat
	$(OS_ROOT)/toolchain/build-toolchain.sh --check
	$(MAKE) -C $(OS_ROOT)/compat check
	@for p in $(PORTS); do \
		if $(MAKE) -s -C $(OS_ROOT)/ports/$$p source >/dev/null 2>&1; then \
			$(MAKE) -C $(OS_ROOT)/ports/$$p check || exit 1; \
		else \
			echo "ports: $$p source not synced (run scripts/sync-openbsd.sh)"; \
		fi; \
	done
	@test -f $(OS_ROOT)/boot/vmlinuz && echo "kernel: OK ($(OS_ROOT)/boot/vmlinuz)"
	@command -v qemu-system-x86_64 >/dev/null && echo "qemu: OK"

init: $(OS_ROOT)/rootfs/init

$(OS_ROOT)/rootfs/init: $(OS_ROOT)/src/init/init.c
	$(CC) -static $(CFLAGS) $< -o $@
	chmod 0755 $@

initramfs: init
	$(OS_ROOT)/scripts/mkinitramfs.sh $(INITRAMFS)

run: initramfs
	$(OS_ROOT)/scripts/run-qemu.sh

clean:
	find $(OS_ROOT)/build -mindepth 1 ! -name '.gitkeep' -delete
	rm -f $(OS_ROOT)/rootfs/init
