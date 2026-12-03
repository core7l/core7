SHELL := /bin/sh

OS_ROOT := $(CURDIR)
CC := $(OS_ROOT)/toolchain/scripts/core7-cc
CFLAGS ?= -O2 -Wall -Wextra
INITRAMFS := $(OS_ROOT)/build/initramfs.img.gz
PORTS := $(notdir $(patsubst %/Makefile,%,$(wildcard $(OS_ROOT)/ports/*/Makefile)))

.PHONY: all check compat ports cpm packages release install-cpm \
	install-packages init shell installer initramfs run clean

all: compat initramfs

compat:
	$(MAKE) -C $(OS_ROOT)/compat

ports:
	@for p in $(PORTS); do \
		$(MAKE) -C $(OS_ROOT)/ports/$$p || exit 1; \
	done

cpm: compat
	$(MAKE) -C $(OS_ROOT)/src/pkg host HOST_BUILD=$(OS_ROOT)/build/host
	$(MAKE) -C $(OS_ROOT)/src/pkg target \
		TARGET_BUILD=$(OS_ROOT)/build/obj/cpm CORE7_CC=$(CC)

packages: cpm ports
	$(OS_ROOT)/scripts/build-cpm-repo.sh

release:
	$(OS_ROOT)/scripts/publish-cpm-release.sh

install-cpm: cpm
	$(MAKE) -C $(OS_ROOT)/src/pkg install \
		TARGET_BUILD=$(OS_ROOT)/build/obj/cpm CORE7_CC=$(CC) \
		DESTDIR=$(OS_ROOT)/rootfs

install-packages: packages install-cpm
	@for p in $(OS_ROOT)/dist/cpm/repo/*.cpm; do \
		$(OS_ROOT)/build/obj/cpm/cpm --root $(OS_ROOT)/rootfs install $$p || exit 1; \
	done

check: compat
	$(OS_ROOT)/toolchain/build-toolchain.sh --check
	$(MAKE) -C $(OS_ROOT)/compat check
	$(MAKE) -C $(OS_ROOT)/src/pkg check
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

shell: compat
	$(MAKE) -C $(OS_ROOT)/ports/ksh install DESTDIR=$(OS_ROOT)/rootfs

installer: shell
	$(MAKE) -C $(OS_ROOT)/ports/core7part install \
		DESTDIR=$(OS_ROOT)/rootfs
	$(MAKE) -C $(OS_ROOT)/ports/openbsd-installer install \
		DESTDIR=$(OS_ROOT)/rootfs

initramfs: init shell install-cpm installer
	$(OS_ROOT)/scripts/mkinitramfs.sh $(INITRAMFS)

run: initramfs
	$(OS_ROOT)/scripts/run-qemu.sh

clean:
	find $(OS_ROOT)/build -mindepth 1 ! -name '.gitkeep' -delete
	rm -f $(OS_ROOT)/rootfs/init
