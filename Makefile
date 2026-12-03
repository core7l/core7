SHELL := /bin/sh

OS_ROOT := $(CURDIR)
CC := $(OS_ROOT)/toolchain/scripts/core7-cc
CFLAGS ?= -O2 -Wall -Wextra
INITRAMFS := $(OS_ROOT)/build/initramfs.img.gz

.PHONY: all check init initramfs run clean

all: initramfs

check:
	$(OS_ROOT)/toolchain/build-toolchain.sh --check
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
