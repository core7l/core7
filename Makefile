SHELL := /bin/sh

OS_ROOT := $(CURDIR)
CC := $(OS_ROOT)/toolchain/scripts/core7-cc
CFLAGS ?= -O2 -Wall -Wextra
INITRAMFS := $(OS_ROOT)/build/initramfs.img.gz
LINUX_VERSION ?= 6.6.21
UPDATE_BUNDLE := $(OS_ROOT)/build/core7-update.tar.gz
PORTS := $(notdir $(patsubst %/Makefile,%,$(wildcard $(OS_ROOT)/ports/*/Makefile)))

.PHONY: all check compat ports cpm packages release install-cpm \
	install-packages init shell installer base-ports firmware rootfs-image \
	initramfs esp-image update-bundle sources \
	bios-image core7resize core7bios core7user install-media disk-image iso checksums \
	kernel kernel-profile runtimes \
	libffi pcre2 zlib glib wayland \
	desktop-runtime desktop-check qemu-smoke run clean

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
	@sh -n $(OS_ROOT)/rootfs/sbin/core7-installer \
		$(OS_ROOT)/rootfs/sbin/core7-update \
		$(OS_ROOT)/rootfs/sbin/core7wifi \
		$(OS_ROOT)/rootfs/etc/rc \
		$(OS_ROOT)/scripts/*.sh
	$(MAKE) -C $(OS_ROOT)/compat check
	$(MAKE) -C $(OS_ROOT)/src/pkg check
	$(MAKE) -C $(OS_ROOT)/src/modutils check CORE7_CC=$(CC)
	$(MAKE) -C $(OS_ROOT)/src/core7resize check CORE7_CC=$(CC)
	$(MAKE) -C $(OS_ROOT)/src/core7bios check CORE7_CC=$(CC)
	$(MAKE) -C $(OS_ROOT)/src/core7user check CORE7_CC=$(CC)
	@for p in $(PORTS); do \
		if $(MAKE) -s -C $(OS_ROOT)/ports/$$p source >/dev/null 2>&1; then \
			$(MAKE) -C $(OS_ROOT)/ports/$$p check || exit 1; \
		else \
			echo "ports: $$p source not synced (run scripts/sync-openbsd.sh)"; \
		fi; \
	done
	@$(OS_ROOT)/scripts/sync-port-sources.sh --check || \
		echo "ports: hardware source not synced (run make sources)"
	@test -f $(OS_ROOT)/boot/vmlinuz && echo "kernel: OK ($(OS_ROOT)/boot/vmlinuz)"
	$(OS_ROOT)/scripts/check-kernel-profile.sh $(OS_ROOT)/boot/vmlinuz
	@command -v qemu-system-x86_64 >/dev/null && echo "qemu: OK"

qemu-smoke: disk-image
	$(OS_ROOT)/scripts/test-qemu-smoke.sh

kernel-profile:
	$(OS_ROOT)/scripts/check-kernel-profile.sh $(OS_ROOT)/boot/vmlinuz

sources:
	$(OS_ROOT)/scripts/sync-port-sources.sh

linux:
	$(OS_ROOT)/scripts/sync-linux.sh --check || \
		$(OS_ROOT)/scripts/sync-linux.sh

kernel-config: linux
	$(OS_ROOT)/scripts/gen-kernel-config.sh

kernel: linux
	$(OS_ROOT)/scripts/build-linux.sh

modutils: compat
	$(MAKE) -C $(OS_ROOT)/src/modutils CORE7_CC=$(CC)

core7resize:
	$(MAKE) -C $(OS_ROOT)/src/core7resize CORE7_CC=$(CC)

core7bios:
	$(MAKE) -C $(OS_ROOT)/src/core7bios CORE7_CC=$(CC)

core7user:
	$(MAKE) -C $(OS_ROOT)/src/core7user CORE7_CC=$(CC)

runtimes:
	$(OS_ROOT)/toolchain/build-runtimes.sh

libffi:
	$(OS_ROOT)/scripts/build-libffi.sh

pcre2:
	$(OS_ROOT)/scripts/build-pcre2.sh

zlib:
	$(OS_ROOT)/scripts/build-zlib.sh

glib: libffi pcre2 zlib
	$(OS_ROOT)/scripts/build-glib.sh

wayland: libffi
	$(OS_ROOT)/scripts/build-wayland.sh

desktop-runtime: glib wayland
	$(OS_ROOT)/scripts/stage-desktop-runtime.sh

desktop-check: desktop-runtime
	$(OS_ROOT)/scripts/check-desktop-stack.sh

init: $(OS_ROOT)/rootfs/init

$(OS_ROOT)/rootfs/sbin/keel: $(OS_ROOT)/src/keel/keel.c
	@mkdir -p $(dir $@)
	$(CC) -static $(CFLAGS) $< -o $@
	chmod 0755 $@

# The kernel's rdinit/init convention requires /init; Keel is the init system
# and lives in /sbin so it can be invoked and identified by name.
$(OS_ROOT)/rootfs/init: $(OS_ROOT)/rootfs/sbin/keel
	ln -sfn sbin/keel $@

shell: compat
	$(MAKE) -C $(OS_ROOT)/ports/ksh install DESTDIR=$(OS_ROOT)/rootfs
	$(MAKE) -C $(OS_ROOT)/ports/csh install DESTDIR=$(OS_ROOT)/rootfs

installer: shell modutils core7resize core7bios core7user
	$(MAKE) -C $(OS_ROOT)/ports/toybox install \
		DESTDIR=$(OS_ROOT)/rootfs
	$(MAKE) -C $(OS_ROOT)/ports/core7part install \
		DESTDIR=$(OS_ROOT)/rootfs
	$(MAKE) -C $(OS_ROOT)/ports/openbsd-installer install \
		DESTDIR=$(OS_ROOT)/rootfs
	$(MAKE) -C $(OS_ROOT)/ports/fastfetch install \
		DESTDIR=$(OS_ROOT)/rootfs
	$(MAKE) -C $(OS_ROOT)/src/modutils install CORE7_CC=$(CC) \
		DESTDIR=$(OS_ROOT)/rootfs
	$(MAKE) -C $(OS_ROOT)/src/core7resize install CORE7_CC=$(CC) \
		DESTDIR=$(OS_ROOT)/rootfs
	$(MAKE) -C $(OS_ROOT)/src/core7bios install CORE7_CC=$(CC) \
		DESTDIR=$(OS_ROOT)/rootfs
	$(MAKE) -C $(OS_ROOT)/src/core7user install CORE7_CC=$(CC) \
		DESTDIR=$(OS_ROOT)/rootfs

base-ports:
	@for p in iw wpa_supplicant openssl curl dropbear nftables alsa-utils; do \
		$(MAKE) -C $(OS_ROOT)/ports/$$p install DESTDIR=$(OS_ROOT)/rootfs || exit 1; \
	done

firmware:
	$(OS_ROOT)/scripts/stage-firmware.sh

rootfs-image: init shell install-cpm installer base-ports firmware desktop-runtime kernel
	$(OS_ROOT)/scripts/mkrootfs-image.sh $(OS_ROOT)/build/core7-rootfs.ext4
	install -d $(OS_ROOT)/rootfs/packages
	install -m 0644 $(OS_ROOT)/build/core7-rootfs.ext4 \
		$(OS_ROOT)/rootfs/packages/core7-rootfs.ext4

initramfs: rootfs-image
	$(OS_ROOT)/scripts/mkinitramfs.sh $(INITRAMFS)

update-bundle: kernel initramfs
	@test -n "$(CORE7_UPDATE_SIGNING_KEY)" || { \
		echo 'update-bundle: set CORE7_UPDATE_SIGNING_KEY to create a signed bundle' >&2; exit 1; \
	}
	@test -f "$(CORE7_UPDATE_SIGNING_KEY)" || { \
		echo 'update-bundle: signing key not found: $(CORE7_UPDATE_SIGNING_KEY)' >&2; exit 1; \
	}
	@command -v openssl >/dev/null || { echo 'update-bundle: openssl is required' >&2; exit 1; }
	rm -rf $(OS_ROOT)/build/update-bundle
	install -d $(OS_ROOT)/build/update-bundle/lib/modules
	install -m 0644 $(OS_ROOT)/boot/vmlinuz \
		$(OS_ROOT)/build/update-bundle/vmlinuz
	install -m 0644 $(INITRAMFS) \
		$(OS_ROOT)/build/update-bundle/initramfs.img.gz
	cp -a $(OS_ROOT)/rootfs/lib/modules/$(LINUX_VERSION) \
		$(OS_ROOT)/build/update-bundle/lib/modules/
	(cd $(OS_ROOT)/build/update-bundle && \
		find . -type f ! -name manifest ! -name manifest.sig -print | LC_ALL=C sort | \
		while IFS= read -r file; do sha256sum "$$file"; done > manifest)
	openssl dgst -sha256 -sign "$(CORE7_UPDATE_SIGNING_KEY)" \
		-out $(OS_ROOT)/build/update-bundle/manifest.sig \
		$(OS_ROOT)/build/update-bundle/manifest
	tar -C $(OS_ROOT)/build/update-bundle -czf $(UPDATE_BUNDLE) .
	@printf 'update-bundle: wrote %s\n' $(UPDATE_BUNDLE)

bios-image:
	$(OS_ROOT)/scripts/build-bios-image.sh

esp-image: initramfs bios-image
	$(OS_ROOT)/scripts/build-esp-image.sh $(OS_ROOT)/build/core7-esp.fat
	install -d $(OS_ROOT)/rootfs/packages
	install -m 0644 $(OS_ROOT)/build/core7-esp.fat \
		$(OS_ROOT)/build/core7-bios-boot.img \
		$(OS_ROOT)/build/core7-bios-core.img \
		$(OS_ROOT)/rootfs/packages/

install-media: esp-image
	$(OS_ROOT)/scripts/mkinitramfs.sh $(INITRAMFS)

disk-image: install-media
	$(OS_ROOT)/scripts/build-disk-image.sh $(OS_ROOT)/build/core7-uefi.img

iso: install-media
	$(OS_ROOT)/scripts/build-iso.sh $(OS_ROOT)/build/core7-installer.iso

checksums:
	cd $(OS_ROOT)/build && sha256sum \
		core7-installer.iso core7-uefi.img core7-rootfs.ext4 \
		core7-esp.fat core7-bios-boot.img core7-bios-core.img \
		initramfs.img.gz > SHA256SUMS

ifneq ($(QEMU_DISK),)
run:
else
run: initramfs
endif
	$(OS_ROOT)/scripts/run-qemu.sh

clean:
	find $(OS_ROOT)/build -mindepth 1 ! -name '.gitkeep' -delete
	rm -f $(OS_ROOT)/rootfs/init $(OS_ROOT)/rootfs/sbin/keel
