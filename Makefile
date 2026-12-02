SHELL := /bin/sh

OS_ROOT := $(CURDIR)
INITRAMFS := $(OS_ROOT)/build/initramfs.img.gz

.PHONY: check initramfs run clean

check:
	$(OS_ROOT)/toolchain/build-toolchain.sh --check
	@test -f $(OS_ROOT)/boot/vmlinuz && echo "kernel: OK ($(OS_ROOT)/boot/vmlinuz)"
	@command -v qemu-system-x86_64 >/dev/null && echo "qemu: OK"

initramfs:
	$(OS_ROOT)/scripts/mkinitramfs.sh $(INITRAMFS)

run: initramfs
	$(OS_ROOT)/scripts/run-qemu.sh

clean:
	rm -rf $(OS_ROOT)/build/*
