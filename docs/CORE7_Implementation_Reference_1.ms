.\" Appendix D — Core7 build and platform sources
.H1 "Appendix D — Core7 build and platform sources"
The listings in this appendix are taken from the repository at build time. They are included as an implementation reference; the source files remain authoritative.

.H2 "File: Makefile"
.ft CR
.ps 7
.vs 8
.nf
\&SHELL := /bin/sh
\&
\&OS_ROOT := $(CURDIR)
\&CC := $(OS_ROOT)/toolchain/scripts/core7-cc
\&CFLAGS ?= -O2 -Wall -Wextra
\&INITRAMFS := $(OS_ROOT)/build/initramfs.img.gz
\&LINUX_VERSION ?= 6.6.21
\&UPDATE_BUNDLE := $(OS_ROOT)/build/core7-update.tar.gz
\&PORTS := $(notdir $(patsubst %/Makefile,%,$(wildcard $(OS_ROOT)/ports/*/Makefile)))
\&
\&.PHONY: all check compat ports cpm packages release install-cpm \\
\&	install-packages init shell installer base-ports firmware rootfs-image \\
\&	initramfs esp-image update-bundle \\
\&	bios-image core7resize core7bios core7user install-media disk-image iso checksums \\
\&	kernel kernel-profile runtimes \\
\&	libffi pcre2 zlib glib wayland \\
\&	desktop-runtime desktop-check qemu-smoke run clean
\&
\&all: compat initramfs
\&
\&compat:
\&	$(MAKE) -C $(OS_ROOT)/compat
\&
\&ports:
\&	@for p in $(PORTS); do \\
\&		$(MAKE) -C $(OS_ROOT)/ports/$$p || exit 1; \\
\&	done
\&
\&cpm: compat
\&	$(MAKE) -C $(OS_ROOT)/src/pkg host HOST_BUILD=$(OS_ROOT)/build/host
\&	$(MAKE) -C $(OS_ROOT)/src/pkg target \\
\&		TARGET_BUILD=$(OS_ROOT)/build/obj/cpm CORE7_CC=$(CC)
\&
\&packages: cpm ports
\&	$(OS_ROOT)/scripts/build-cpm-repo.sh
\&
\&release:
\&	$(OS_ROOT)/scripts/publish-cpm-release.sh
\&
\&install-cpm: cpm
\&	$(MAKE) -C $(OS_ROOT)/src/pkg install \\
\&		TARGET_BUILD=$(OS_ROOT)/build/obj/cpm CORE7_CC=$(CC) \\
\&		DESTDIR=$(OS_ROOT)/rootfs
\&
\&install-packages: packages install-cpm
\&	@for p in $(OS_ROOT)/dist/cpm/repo/*.cpm; do \\
\&		$(OS_ROOT)/build/obj/cpm/cpm --root $(OS_ROOT)/rootfs install $$p || exit 1; \\
\&	done
\&
\&check: compat
\&	$(OS_ROOT)/toolchain/build-toolchain.sh --check
\&	@sh -n $(OS_ROOT)/rootfs/sbin/core7-installer \\
\&		$(OS_ROOT)/rootfs/sbin/core7-update \\
\&		$(OS_ROOT)/rootfs/sbin/core7wifi \\
\&		$(OS_ROOT)/rootfs/etc/rc \\
\&		$(OS_ROOT)/scripts/*.sh
\&	$(MAKE) -C $(OS_ROOT)/compat check
\&	$(MAKE) -C $(OS_ROOT)/src/pkg check
\&	$(MAKE) -C $(OS_ROOT)/src/modutils check CORE7_CC=$(CC)
\&	$(MAKE) -C $(OS_ROOT)/src/core7resize check CORE7_CC=$(CC)
\&	$(MAKE) -C $(OS_ROOT)/src/core7bios check CORE7_CC=$(CC)
\&	$(MAKE) -C $(OS_ROOT)/src/core7user check CORE7_CC=$(CC)
\&	@for p in $(PORTS); do \\
\&		if $(MAKE) -s -C $(OS_ROOT)/ports/$$p source >/dev/null 2>&1; then \\
\&			$(MAKE) -C $(OS_ROOT)/ports/$$p check || exit 1; \\
\&		else \\
\&			echo "ports: $$p source not synced (run scripts/sync-openbsd.sh)"; \\
\&		fi; \\
\&	done
\&	@test -f $(OS_ROOT)/boot/vmlinuz && echo "kernel: OK ($(OS_ROOT)/boot/vmlinuz)"
\&	$(OS_ROOT)/scripts/check-kernel-profile.sh $(OS_ROOT)/boot/vmlinuz
\&	@command -v qemu-system-x86_64 >/dev/null && echo "qemu: OK"
\&
\&qemu-smoke: initramfs
\&	$(OS_ROOT)/scripts/test-qemu-smoke.sh
\&
\&kernel-profile:
\&	$(OS_ROOT)/scripts/check-kernel-profile.sh $(OS_ROOT)/boot/vmlinuz
\&
\&linux:
\&	$(OS_ROOT)/scripts/sync-linux.sh --check || \\
\&		$(OS_ROOT)/scripts/sync-linux.sh
\&
\&kernel-config: linux
\&	$(OS_ROOT)/scripts/gen-kernel-config.sh
\&
\&kernel: linux
\&	$(OS_ROOT)/scripts/build-linux.sh
\&
\&modutils: compat
\&	$(MAKE) -C $(OS_ROOT)/src/modutils CORE7_CC=$(CC)
\&
\&core7resize:
\&	$(MAKE) -C $(OS_ROOT)/src/core7resize CORE7_CC=$(CC)
\&
\&core7bios:
\&	$(MAKE) -C $(OS_ROOT)/src/core7bios CORE7_CC=$(CC)
\&
\&core7user:
\&	$(MAKE) -C $(OS_ROOT)/src/core7user CORE7_CC=$(CC)
\&
\&runtimes:
\&	$(OS_ROOT)/toolchain/build-runtimes.sh
\&
\&libffi:
\&	$(OS_ROOT)/scripts/build-libffi.sh
\&
\&pcre2:
\&	$(OS_ROOT)/scripts/build-pcre2.sh
\&
\&zlib:
\&	$(OS_ROOT)/scripts/build-zlib.sh
\&
\&glib: libffi pcre2 zlib
\&	$(OS_ROOT)/scripts/build-glib.sh
\&
\&wayland: libffi
\&	$(OS_ROOT)/scripts/build-wayland.sh
\&
\&desktop-runtime: glib wayland
\&	$(OS_ROOT)/scripts/stage-desktop-runtime.sh
\&
\&desktop-check: desktop-runtime
\&	$(OS_ROOT)/scripts/check-desktop-stack.sh
\&
\&init: $(OS_ROOT)/rootfs/init
\&
\&$(OS_ROOT)/rootfs/sbin/keel: $(OS_ROOT)/src/keel/keel.c
\&	@mkdir -p $(dir $@)
\&	$(CC) -static $(CFLAGS) $< -o $@
\&	chmod 0755 $@
\&
\&# The kernel's rdinit/init convention requires /init; Keel is the init system
\&# and lives in /sbin so it can be invoked and identified by name.
\&$(OS_ROOT)/rootfs/init: $(OS_ROOT)/rootfs/sbin/keel
\&	ln -sfn sbin/keel $@
\&
\&shell: compat
\&	$(MAKE) -C $(OS_ROOT)/ports/ksh install DESTDIR=$(OS_ROOT)/rootfs
\&	$(MAKE) -C $(OS_ROOT)/ports/csh install DESTDIR=$(OS_ROOT)/rootfs
\&
\&installer: shell modutils core7resize core7bios core7user
\&	$(MAKE) -C $(OS_ROOT)/ports/toybox install \\
\&		DESTDIR=$(OS_ROOT)/rootfs
\&	$(MAKE) -C $(OS_ROOT)/ports/core7part install \\
\&		DESTDIR=$(OS_ROOT)/rootfs
\&	$(MAKE) -C $(OS_ROOT)/ports/openbsd-installer install \\
\&		DESTDIR=$(OS_ROOT)/rootfs
\&	$(MAKE) -C $(OS_ROOT)/ports/fastfetch install \\
\&		DESTDIR=$(OS_ROOT)/rootfs
\&	$(MAKE) -C $(OS_ROOT)/src/modutils install CORE7_CC=$(CC) \\
\&		DESTDIR=$(OS_ROOT)/rootfs
\&	$(MAKE) -C $(OS_ROOT)/src/core7resize install CORE7_CC=$(CC) \\
\&		DESTDIR=$(OS_ROOT)/rootfs
\&	$(MAKE) -C $(OS_ROOT)/src/core7bios install CORE7_CC=$(CC) \\
\&		DESTDIR=$(OS_ROOT)/rootfs
\&	$(MAKE) -C $(OS_ROOT)/src/core7user install CORE7_CC=$(CC) \\
\&		DESTDIR=$(OS_ROOT)/rootfs
\&
\&base-ports:
\&	@for p in iw wpa_supplicant openssl curl dropbear nftables alsa-utils; do \\
\&		$(MAKE) -C $(OS_ROOT)/ports/$$p install DESTDIR=$(OS_ROOT)/rootfs || exit 1; \\
\&	done
\&
\&firmware:
\&	$(OS_ROOT)/scripts/stage-firmware.sh
\&
\&rootfs-image: init shell install-cpm installer base-ports firmware desktop-runtime kernel
\&	$(OS_ROOT)/scripts/mkrootfs-image.sh $(OS_ROOT)/build/core7-rootfs.ext4
\&	install -d $(OS_ROOT)/rootfs/packages
\&	install -m 0644 $(OS_ROOT)/build/core7-rootfs.ext4 \\
\&		$(OS_ROOT)/rootfs/packages/core7-rootfs.ext4
\&
\&initramfs: rootfs-image
\&	$(OS_ROOT)/scripts/mkinitramfs.sh $(INITRAMFS)
\&
\&update-bundle: kernel initramfs
\&	@test -n "$(CORE7_UPDATE_SIGNING_KEY)" || { \\
\&		echo 'update-bundle: set CORE7_UPDATE_SIGNING_KEY to create a signed bundle' >&2; exit 1; \\
\&	}
\&	@test -f "$(CORE7_UPDATE_SIGNING_KEY)" || { \\
\&		echo 'update-bundle: signing key not found: $(CORE7_UPDATE_SIGNING_KEY)' >&2; exit 1; \\
\&	}
\&	@command -v openssl >/dev/null || { echo 'update-bundle: openssl is required' >&2; exit 1; }
\&	rm -rf $(OS_ROOT)/build/update-bundle
\&	install -d $(OS_ROOT)/build/update-bundle/lib/modules
\&	install -m 0644 $(OS_ROOT)/boot/vmlinuz \\
\&		$(OS_ROOT)/build/update-bundle/vmlinuz
\&	install -m 0644 $(INITRAMFS) \\
\&		$(OS_ROOT)/build/update-bundle/initramfs.img.gz
\&	cp -a $(OS_ROOT)/rootfs/lib/modules/$(LINUX_VERSION) \\
\&		$(OS_ROOT)/build/update-bundle/lib/modules/
\&	(cd $(OS_ROOT)/build/update-bundle && \\
\&		find . -type f ! -name manifest ! -name manifest.sig -print | LC_ALL=C sort | \\
\&		while IFS= read -r file; do sha256sum "$$file"; done > manifest)
\&	openssl dgst -sha256 -sign "$(CORE7_UPDATE_SIGNING_KEY)" \\
\&		-out $(OS_ROOT)/build/update-bundle/manifest.sig \\
\&		$(OS_ROOT)/build/update-bundle/manifest
\&	tar -C $(OS_ROOT)/build/update-bundle -czf $(UPDATE_BUNDLE) .
\&	@printf 'update-bundle: wrote %s\\n' $(UPDATE_BUNDLE)
\&
\&bios-image:
\&	$(OS_ROOT)/scripts/build-bios-image.sh
\&
\&esp-image: initramfs bios-image
\&	$(OS_ROOT)/scripts/build-esp-image.sh $(OS_ROOT)/build/core7-esp.fat
\&	install -d $(OS_ROOT)/rootfs/packages
\&	install -m 0644 $(OS_ROOT)/build/core7-esp.fat \\
\&		$(OS_ROOT)/build/core7-bios-boot.img \\
\&		$(OS_ROOT)/build/core7-bios-core.img \\
\&		$(OS_ROOT)/rootfs/packages/
\&
\&install-media: esp-image
\&	$(OS_ROOT)/scripts/mkinitramfs.sh $(INITRAMFS)
\&
\&disk-image: install-media
\&	$(OS_ROOT)/scripts/build-disk-image.sh $(OS_ROOT)/build/core7-uefi.img
\&
\&iso: install-media
\&	$(OS_ROOT)/scripts/build-iso.sh $(OS_ROOT)/build/core7-installer.iso
\&
\&checksums:
\&	cd $(OS_ROOT)/build && sha256sum \\
\&		core7-installer.iso core7-uefi.img core7-rootfs.ext4 \\
\&		core7-esp.fat core7-bios-boot.img core7-bios-core.img \\
\&		initramfs.img.gz > SHA256SUMS
\&
\&ifneq ($(QEMU_DISK),)
\&run:
\&else
\&run: initramfs
\&endif
\&	$(OS_ROOT)/scripts/run-qemu.sh
\&
\&clean:
\&	find $(OS_ROOT)/build -mindepth 1 ! -name '.gitkeep' -delete
\&	rm -f $(OS_ROOT)/rootfs/init $(OS_ROOT)/rootfs/sbin/keel

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: README.md"
.ft CR
.ps 7
.vs 8
.nf
\&core7
\&=====
\&
\&Linux 6.6.21 + musl 1.2.5 + OpenBSD userland (x86_64).
\&Built with Clang/LLD. No glibc or GNU target binaries.
\&
\&Directories:
\&
\&  assets/     logos and mascot SVGs
\&  boot/       kernel image (vmlinuz)
\&  toolchain/  core7-cc wrappers and musl sysroot
\&  compat/     BSD -> musl compatibility layer
\&  src/        init, sbin, installer helpers, and the core7-cpm submodule
\&  ports/      upstream OpenBSD programs built against compat/
\&  vendor/     fetched upstream source (not tracked)
\&  dist/       downloaded upstream archives (not tracked)
\&  rootfs/     target filesystem tree
\&  scripts/    initramfs, qemu and upstream sync helpers
\&
\&Usage:
\&
\&  make check
\&  scripts/sync-openbsd.sh        # fetch upstream sources for ports/
\&  scripts/sync-fastfetch.sh      # fetch fastfetch for ports/fastfetch
\&  make ports                    # build every synced port
\&  make kernel                   # build Linux 6.6.21 and install its modules
\&  make kernel-profile           # audit the embedded kernel config
\&  make shell                    # build/install oksh and csh as /bin/sh, /bin/csh
\&  make -C ports/fastfetch check # build the Core7 fetch program
\&  scripts/sync-openbsd-installer.sh
\&  make installer                # install upstream OpenBSD installer scripts
\&  make -C ports/cat check
\&  make cpm                      # build host and static target cpm
\&  make -C src/pkg check
\&  make packages                 # build packages in a temporary/local repo
\&  make release CPM_VERSION=7.6-3  # publish packages as a GitHub Release
\&  make install-packages         # install the port packages into rootfs
\&  make bios-image               # build the GRUB BIOS boot payloads
\&  make iso                      # build a hybrid BIOS/UEFI installer ISO
\&  make disk-image               # build a hybrid BIOS/UEFI raw disk image
\&  make checksums                # write SHA256SUMS for the built images
\&  QEMU_INSTALLER=1 make run     # boot the OpenBSD-style package installer
\&  . ./env.sh
\&  make run
\&
\&Package manager:
\&
\&  cpm stores installed manifests in /var/db/cpm/installed and treats
\&  /var/cache/cpm/packages as disposable archive cache. `make release` builds
\&  packages in /tmp, creates SHA256SUMS and uploads INDEX plus all .cpm files
\&  to the core7-packages GitHub Release. See src/pkg/README.md for the format.
\&
\&Boot image:
\&
\&  The initramfs contains the upstream oksh shell, linked as `/bin/ksh` and
\&  `/bin/sh`, the upstream OpenBSD `csh`, and the upstream OpenBSD `install.sub`,
\&  `install.md`, and `dot.profile` sources. `/sbin/core7-installer` keeps
\&  OpenBSD's Install/Upgrade/Autoinstall/Shell entry flow for Core7 packages.
\&  Set `CORE7_NATIVE_INSTALLER=1` to enter the upstream disk installer directly;
\&  that path requires the OpenBSD disk/network utility set in the ramdisk.
\&
\&  The base rootfs also carries `/etc/passwd`, `/etc/group`, `/etc/hosts`,
\&  `/etc/hostname`, `/etc/motd`, `/etc/shells`, and csh startup files. The
\&  default login shell is `/bin/sh`; run `csh` for the C shell.
\&
\&Hardware installer:
\&
\&  `make iso` creates `build/core7-installer.iso`, a hybrid BIOS/UEFI image.
\&  The installer scans `/sys/block` for whole disks, shows their size and
\&  model, and refuses to touch the medium it booted from. After the exact
\&  `ERASE-AND-INSTALL` confirmation it writes a GPT layout:
\&
\&    p1  EFI System Partition (FAT32, label CORE7_EFI)
\&    p2  BIOS Boot partition
\&    p3  CORE7_SYS ext4 root, sized to the rest of the disk
\&
\&  It writes the ESP payload, the root image, and the GRUB BIOS boot chain,
\&  then mounts the new root and grows the ext4 filesystem to fill p3 with
\&  `core7resize`. Both UEFI and legacy BIOS machines can boot the installed
\&  disk; the ESP fallback path is `\\EFI\\BOOT\\BOOTX64.EFI` and the shared
\&  `/grub.cfg` on the FAT partition can be edited.
\&
\&  `make disk-image` creates `build/core7-uefi.img`, a hybrid BIOS/UEFI raw
\&  image for QEMU or USB writing. Verify the destination device before using
\&  `dd`.
\&
\&  The installed kernel command line uses `core7.root=LABEL=CORE7_SYS`.
\&  Keel, the Core7 init system, is PID 1. It finds that ext4 label, moves
\&  `/proc`, `/sys`, `/dev`, `/run`, and `/tmp` into the persistent root, then
\&  re-executes `/init` (a symlink to `/sbin/keel`). The installed root also
\&  carries `/etc/fstab` with the same label.
\&
\&  The initramfs carries the NVMe, virtio-blk, USB storage/UAS, and HID
\&  modules needed to see a target disk. AHCI/SATA and the USB host
\&  controllers are built into the kernel.
\&
\&  `make kernel-profile` validates that the checked-in kernel is an x86_64
\&  bzImage with an EFI stub. Set `CORE7_KERNEL_CONFIG` to audit the complete
\&  source-build `.config` against
\&  `kernel/profiles/x86_64-uefi-generic.fragment`. Firmware is staged
\&  explicitly through `CORE7_FIRMWARE_DIR`; see `firmware/README.md`.
\&  To boot the persistent-root disk image in QEMU:
\&
\&  ```sh
\&  QEMU_DISK=build/core7-uefi.img \\
\&  QEMU_BIOS=/usr/share/qemu/edk2-x86_64-code.fd make run
\&  ```
\&
\&  Split EDK2/OVMF `*-code.fd` firmware is mapped through pflash and its
\&  variable store is kept in `build/qemu-uefi-vars.fd`; set `QEMU_VARS` to use
\&  a different template. Without `QEMU_DISK`, `make run` boots the host-built
\&  kernel and initramfs only. The kernel build requires the host `elfutils`
\&  development headers because Linux `objtool` uses libelf.
\&
\&The package manager is developed independently at:
\&  https://github.com/core7l/core7-cpm
\&
\&The public binary package repository is:
\&  https://github.com/core7l/core7-packages

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: kernel/README.md"
.ft CR
.ps 7
.vs 8
.nf
\&# Core7 kernel
\&
\&Core7 builds Linux 6.6.21 from the pinned source in `vendor/linux/6.6.21`
\&(fetched by `scripts/sync-linux.sh`).  The full generated configuration lives
\&in `kernel/configs/x86_64-hardware.config`; the deltas over
\&`x86_64_defconfig` are recorded in `kernel/configs/x86_64-hardware.fragment`.
\&
\&## Build
\&
\&```sh
\&scripts/sync-linux.sh          # fetch vendor/linux/6.6.21
\&make kernel                    # build bzImage + modules_install into rootfs
\&make initramfs                 # rebuild the boot image with storage/HID modules
\&```
\&
\&`make kernel` installs the kernel to `boot/vmlinuz` and the modules to
\&`rootfs/lib/modules/6.6.21/`.  It runs the host `depmod` as well, so the
\&persistent root and the initramfs both get a valid `modules.dep`.
\&
\&Regenerate the checked-in `.config` after changing the fragment:
\&
\&```sh
\&make kernel-config
\&```
\&
\&## Host requirements
\&
\&The kernel build needs a normal kernel toolchain (`gcc`, `make`, `flex`,
\&`bison`, `bc`, `perl`, `openssl`) plus the `libelf` development headers for
\&`objtool` (`elfutils-devel` on most distributions).  If the headers are not in
\&the default search path, point the build at them:
\&
\&```sh
\&export CORE7_LIBELF_INCLUDE=/path/to/elfutils/include
\&export CORE7_LIBELF_LIBDIR=/path/to/elfutils/lib
\&export CORE7_LIBELF_LIBS="-L$CORE7_LIBELF_LIBDIR -lelf -lzstd -lz"
\&make kernel
\&```
\&
\&`scripts/build-linux.sh` also accepts a staged tree under
\&`build/host/elfutils/usr` (headers in `include/`, `libelf.a` in `lib/`).
\&`scripts/host-pkg-config` is the small `pkg-config` shim used for that case.
\&
\&The checked-in config sets `CONFIG_WERROR=n` so compilers newer than the
\&6.6.21 release (for example GCC 14's `calloc-transposed-args` diagnostic in
\&btrfs) produce warnings instead of breaking the build.  Upstream sources are
\&never patched.
\&
\&## Hardware coverage
\&
\&The profile keeps the boot path self-contained:
\&
\&- built in: EFI stub, GPT/FAT/ext4, AHCI/SATA, SCSI disk, USB host controllers,
\&  simple framebuffer console, e1000/e1000e, ACPI battery/thermal/fan, RTC;
\&- modules in the initramfs: NVMe, USB storage/UAS, virtio block, HID and USB
\&  HID;
\&- modules in the persistent root: Wi-Fi (Intel, Realtek, Qualcomm, MediaTek),
\&  Intel/AMD/NVIDIA DRM, HDA/USB audio, webcams, Bluetooth, XFS/Btrfs/exFAT/NTFS.
\&
\&`modprobe` and `depmod` are built from `src/modutils` and installed to
\&`/sbin`.  The initramfs includes `/sbin/modprobe` plus the storage and HID
\&module trees, and `/init` loads them before the root pivot.
\&
\&## Validation
\&
\&`make kernel-profile` reads the `.config` embedded through `CONFIG_IKCONFIG`
\&and checks it against `kernel/profiles/x86_64-uefi-generic.fragment`.  The
\&`CONFIG_IKCONFIG_PROC` option also exposes `/proc/config.gz` on the running
\&system.
\&
\&Vendor firmware is still staged separately; see `firmware/README.md`.

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: kernel/configs/x86_64-hardware.fragment"
.ft CR
.ps 7
.vs 8
.nf
\&# Core7 x86_64 hardware profile deltas over x86_64_defconfig.
\&#
\&# Boot-critical storage and USB host controllers stay built in so the kernel
\&# can reach the installer media and the persistent root without a module
\&# loader.  Hot-plug storage, HID, Wi-Fi, GPU, audio and camera drivers are
\&# modules so they can be loaded only on the machines that need them.
\&CONFIG_MODULES=y
\&CONFIG_MODULE_UNLOAD=y
\&CONFIG_MODULE_SIG=y
\&CONFIG_MODULE_SIG_FORCE=y
\&CONFIG_MODULE_SIG_SHA256=y
\&CONFIG_MODULE_SIG_ALL=y
\&CONFIG_MODULE_COMPRESS_NONE=y
\&# GCC 14 adds diagnostics that 6.6.21 predates (for example btrfs
\&# calloc-transposed-args); keep them as warnings rather than patching upstream.
\&CONFIG_WERROR=n
\&CONFIG_LOCALVERSION=""
\&CONFIG_LOCALVERSION_AUTO=n
\&CONFIG_IKCONFIG=y
\&CONFIG_IKCONFIG_PROC=y
\&
\&CONFIG_ATA=y
\&CONFIG_SATA_AHCI=y
\&CONFIG_SCSI=y
\&CONFIG_BLK_DEV_SD=y
\&CONFIG_BLK_DEV_NVME=m
\&CONFIG_NVME_CORE=m
\&CONFIG_USB_STORAGE=m
\&CONFIG_USB_UAS=m
\&CONFIG_VIRTIO=y
\&CONFIG_VIRTIO_PCI=y
\&CONFIG_VIRTIO_BLK=m
\&
\&CONFIG_USB_XHCI_HCD=y
\&CONFIG_USB_EHCI_HCD=y
\&CONFIG_USB_OHCI_HCD=y
\&CONFIG_USB_UHCI_HCD=y
\&CONFIG_HID=y
\&CONFIG_HID_GENERIC=m
\&CONFIG_USB_HID=m
\&CONFIG_HID_MULTITOUCH=m
\&CONFIG_INPUT_EVDEV=y
\&
\&CONFIG_EXT4_FS=y
\&CONFIG_VFAT_FS=y
\&CONFIG_XFS_FS=m
\&CONFIG_BTRFS_FS=m
\&CONFIG_EXFAT_FS=m
\&CONFIG_NTFS3_FS=m
\&CONFIG_FUSE_FS=m
\&CONFIG_ISO9660_FS=y
\&CONFIG_SQUASHFS=m
\&CONFIG_OVERLAY_FS=m
\&
\&CONFIG_E1000=y
\&CONFIG_E1000E=y
\&CONFIG_IGB=m
\&CONFIG_IGC=m
\&CONFIG_R8169=m
\&CONFIG_CFG80211=m
\&CONFIG_MAC80211=m
\&CONFIG_IWLWIFI=m
\&CONFIG_IWLMVM=m
\&CONFIG_RTW88=m
\&CONFIG_RTW88_PCI=m
\&CONFIG_RTW88_8822BE=m
\&CONFIG_RTW88_8822CE=m
\&CONFIG_RTW88_8821CE=m
\&CONFIG_ATH10K=m
\&CONFIG_ATH10K_PCI=m
\&CONFIG_ATH11K=m
\&CONFIG_ATH11K_PCI=m
\&CONFIG_CRYPTO_MICHAEL_MIC=m
\&CONFIG_MT76_CORE=m
\&CONFIG_MT76x2E=m
\&CONFIG_MT7921E=m
\&CONFIG_BT=m
\&CONFIG_BT_HCIBTUSB=m
\&
\&CONFIG_DRM_SIMPLEDRM=y
\&CONFIG_DRM_FBDEV_EMULATION=y
\&CONFIG_DRM_I915=m
\&CONFIG_DRM_AMDGPU=m
\&CONFIG_DRM_NOUVEAU=m
\&CONFIG_SND_HDA_INTEL=m
\&CONFIG_SND_USB_AUDIO=m
\&CONFIG_MEDIA_SUPPORT=m
\&CONFIG_MEDIA_SUPPORT_FILTER=n
\&CONFIG_MEDIA_CAMERA_SUPPORT=y
\&CONFIG_MEDIA_USB_SUPPORT=y
\&CONFIG_USB_VIDEO_CLASS=m
\&CONFIG_ACPI_BATTERY=y
\&CONFIG_ACPI_THERMAL=y
\&CONFIG_ACPI_FAN=y
\&CONFIG_CPU_FREQ=y
\&CONFIG_X86_PKG_TEMP_THERMAL=m
\&CONFIG_HWMON=y
\&CONFIG_WATCHDOG=y
\&CONFIG_RTC_CLASS=y
\&CONFIG_RTC_DRV_CMOS=y
\&CONFIG_EFIVAR_FS=y
\&CONFIG_HW_RANDOM=y
\&CONFIG_DEVTMPFS=y
\&CONFIG_DEVTMPFS_MOUNT=y
\&CONFIG_TMPFS=y
\&CONFIG_PROC_FS=y
\&CONFIG_SYSFS=y
\&CONFIG_BLK_DEV_INITRD=y
\&
\&# Compressed firmware support (.zst)
\&CONFIG_FW_LOADER_COMPRESS=y
\&CONFIG_FW_LOADER_COMPRESS_ZSTD=y
\&
\&# MMC / eMMC / SDHCI
\&CONFIG_MMC=y
\&CONFIG_MMC_BLOCK=y
\&CONFIG_MMC_SDHCI=y
\&CONFIG_MMC_SDHCI_PCI=y
\&CONFIG_MMC_SDHCI_ACPI=y
\&CONFIG_MMC_SDHCI_PLTFM=y
\&
\&# Additional wired and USB NICs
\&CONFIG_REALTEK_PHY=m
\&CONFIG_ATLANTIC=m
\&CONFIG_ALX=m
\&CONFIG_TIGON3=m
\&CONFIG_BNXT=m
\&CONFIG_USB_NET_DRIVERS=m
\&CONFIG_USB_RTL8152=m
\&CONFIG_USB_NET_CDCETHER=m
\&CONFIG_USB_NET_AX88179_178A=m
\&
\&# Netfilter / nftables / iptables
\&CONFIG_NETFILTER=y
\&CONFIG_NETFILTER_ADVANCED=y
\&CONFIG_NF_CONNTRACK=m
\&CONFIG_NF_TABLES=m
\&CONFIG_NF_TABLES_INET=y
\&CONFIG_NF_TABLES_IPV4=y
\&CONFIG_NF_TABLES_IPV6=y
\&CONFIG_NFT_CT=m
\&CONFIG_NFT_COUNTER=m
\&CONFIG_NFT_LOG=m
\&CONFIG_NFT_LIMIT=m
\&CONFIG_NFT_NAT=m
\&CONFIG_NFT_MASQ=m
\&CONFIG_NFT_REDIR=m
\&CONFIG_NFT_REJECT=m
\&CONFIG_NF_NAT=m
\&CONFIG_NF_REJECT_IPV4=m
\&CONFIG_NF_REJECT_IPV6=m
\&CONFIG_IP_NF_IPTABLES=m
\&CONFIG_IP_NF_FILTER=m
\&CONFIG_IP_NF_NAT=m
\&CONFIG_IP6_NF_IPTABLES=m
\&CONFIG_IP6_NF_FILTER=m
\&
\&# Audio codecs
\&CONFIG_SND_HDA_CODEC_REALTEK=m
\&CONFIG_SND_HDA_CODEC_HDMI=m
\&CONFIG_SND_HDA_GENERIC=m
\&
\&# Input uinput/mousedev for Wayland/desktop
\&CONFIG_INPUT_UINPUT=m
\&CONFIG_INPUT_MOUSEDEV=y
\&
\&# Wireless families with staged firmware.
\&CONFIG_RTW89=m
\&CONFIG_RTW89_PCI=m
\&CONFIG_RTL8XXXU=m
\&CONFIG_ATH9K=m
\&CONFIG_ATH9K_PCI=m
\&CONFIG_ATH9K_HTC=m
\&CONFIG_MT7601U=m
\&CONFIG_MT76x0U=m
\&CONFIG_MT76x2E=m
\&CONFIG_BRCMFMAC=m
\&CONFIG_MWIFIEX=m
\&CONFIG_MWIFIEX_PCIE=m
\&CONFIG_RTW89_8851BE=m
\&CONFIG_RTW89_8852AE=m
\&CONFIG_RTW89_8852BE=m
\&CONFIG_RTW89_8852CE=m
\&CONFIG_RTW89_8922AE=m

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: kernel/profiles/x86_64-uefi-generic.fragment"
.ft CR
.ps 7
.vs 8
.nf
\&# Core7 x86_64 UEFI hardware profile.
\&#
\&# These values are required in the final .config.  Boot-critical storage and
\&# USB host controllers must be built in; hot-plug storage, HID, Wi-Fi, GPU and
\&# audio drivers may be modules loaded from the initramfs or the persistent
\&# root filesystem.
\&CONFIG_EFI=y
\&CONFIG_EFI_STUB=y
\&CONFIG_EFI_PARTITION=y
\&CONFIG_EXT4_FS=y
\&CONFIG_VFAT_FS=y
\&CONFIG_MODULES=y
\&CONFIG_MODULE_UNLOAD=y
\&CONFIG_MODULE_SIG=y
\&CONFIG_MODULE_SIG_FORCE=y
\&CONFIG_MODULE_SIG_SHA256=y
\&CONFIG_IKCONFIG=y
\&CONFIG_IKCONFIG_PROC=y
\&CONFIG_ATA=y
\&CONFIG_SATA_AHCI=y
\&CONFIG_SCSI=y
\&CONFIG_BLK_DEV_SD=y
\&CONFIG_BLK_DEV_NVME=m
\&CONFIG_NVME_CORE=m
\&CONFIG_USB_STORAGE=m
\&CONFIG_USB_UAS=m
\&CONFIG_VIRTIO=y
\&CONFIG_VIRTIO_PCI=y
\&CONFIG_VIRTIO_BLK=m
\&CONFIG_USB_XHCI_HCD=y
\&CONFIG_HID=y
\&CONFIG_HID_GENERIC=m
\&CONFIG_USB_HID=m
\&CONFIG_E1000=y
\&CONFIG_E1000E=y
\&CONFIG_DRM_SIMPLEDRM=y
\&CONFIG_FRAMEBUFFER_CONSOLE=y
\&CONFIG_DEVTMPFS=y
\&CONFIG_TMPFS=y
\&CONFIG_PROC_FS=y
\&CONFIG_SYSFS=y
\&CONFIG_BLK_DEV_INITRD=y

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: rootfs/etc/rc"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&
\&export PATH=/bin:/sbin:/usr/bin:/usr/sbin
\&export HOME=/root
\&mkdir -p /run/core7
\&boot_log=/run/core7/boot.log
\&log_event()
\&{
\&	printf '%s\\n' "$*" >>"$boot_log"
\&	printf '%s\\n' "$*"
\&}
\&
\&printf 'Core7 userspace ready\\n'
\&[ -f /etc/motd ] && cat /etc/motd
\&if [ -r /etc/hostname ]; then
\&	hostname "$(cat /etc/hostname)" 2>/dev/null || true
\&fi
\&
\&# Toybox ping uses SOCK_DGRAM ping sockets, which the kernel gates by
\&# net.ipv4.ping_group_range.  Open the range so the console shell can use
\&# ping without a manual sysctl.
\&if [ -w /proc/sys/net/ipv4/ping_group_range ]; then
\&	printf '0 99999999\\n' \\
\&	    > /proc/sys/net/ipv4/ping_group_range 2>/dev/null || true
\&fi
\&
\&# Load hardware-specific drivers when the kernel build selected them as
\&# modules.  Storage and HID modules are already loaded by /init from the
\&# initramfs; this covers devices discovered after the root pivot.
\&MODPROBE=/sbin/modprobe
\&[ -x "$MODPROBE" ] || MODPROBE=/bin/modprobe
\&if [ -x "$MODPROBE" ]; then
\&	"$MODPROBE" -a i915 amdgpu nouveau e1000e igb igc r8169 ixgbe ice i40e \\
\&		atl1c alx iwlwifi rtw88_pci rtw89_pci ath10k_pci ath11k_pci \\
\&		mt7921e mt7925e rtl8xxxu ath9k snd_hda_intel snd_usb_audio \\
\&		usb_storage uas nf_tables nfnetlink nf_conntrack nft_ct \\
\&		nf_nat nft_nat nft_reject >/dev/null 2>&1 || true
\&fi
\&
\&# First-boot root password setup when shadow entry is locked.
\&if ! grep -qw 'core7.autologin=1' /proc/cmdline 2>/dev/null; then
\&	if [ -f /etc/shadow ] && grep -q '^root:[!*]:' /etc/shadow && [ -t 0 ]; then
\&		printf '\\nCore7 first boot: please set a root password.\\n'
\&		if [ -x /sbin/core7user ]; then
\&			until /sbin/core7user passwd root; do
\&				printf 'Password setup failed, please try again.\\n'
\&			done
\&		elif [ -x /bin/passwd ]; then
\&			until /bin/passwd -a sha256 root; do
\&				printf 'Password setup failed, please try again.\\n'
\&			done
\&		fi
\&	fi
\&fi
\&
\&# /etc/rc is a short-lived child of PID 1. Keep the network worker alive
\&# after this shell exits and hands control to the login shell.
\&trap '' HUP
\&
\&firewall_ok=1
\&if [ "${CORE7_FIREWALL:-1}" = 1 ]; then
\&	if [ ! -x /sbin/nft ] || [ ! -f /etc/nftables.conf ]; then
\&		firewall_ok=0
\&		log_event 'firewall: nftables or policy is missing; network services disabled'
\&	elif /sbin/nft -f /etc/nftables.conf >/dev/null 2>&1; then
\&		log_event 'firewall: active'
\&	else
\&		firewall_ok=0
\&		log_event 'firewall: policy load failed; network services disabled'
\&	fi
\&else
\&	log_event 'firewall: explicitly disabled by CORE7_FIREWALL=0'
\&fi
\&
\&if [ "$firewall_ok" = 1 ] && [ "${CORE7_SSH:-1}" = 1 ] &&
\&    [ -x /usr/sbin/dropbear ]; then
\&	mkdir -p /etc/dropbear
\&	if [ ! -f /etc/dropbear/dropbear_ed25519_host_key ] && [ -x /usr/bin/dropbearkey ]; then
\&		/usr/bin/dropbearkey -t ed25519 -f /etc/dropbear/dropbear_ed25519_host_key >/dev/null 2>&1 || true
\&	fi
\&	if /usr/sbin/dropbear -R >/dev/null 2>&1; then
\&		log_event 'ssh: dropbear started'
\&	else
\&		log_event 'ssh: dropbear failed to start'
\&	fi
\&fi
\&
\&# Bring up wireless interfaces with wpa_supplicant when a configuration is
\&# present.  The supplicant runs in the background; the DHCP worker below waits
\&# for the link to associate before asking for a lease.
\&is_wireless() {
\&	[ -d "/sys/class/net/$1/wireless" ] || [ -d "/sys/class/net/$1/phy80211" ]
\&}
\&
\&if [ "$firewall_ok" = 1 ] && [ "${CORE7_WIFI:-1}" = 1 ] &&
\&    [ -x /sbin/wpa_supplicant ] &&
\&    [ -f /etc/wpa_supplicant.conf ]; then
\&	if command -v rfkill >/dev/null 2>&1; then
\&		rfkill unblock wifi >/dev/null 2>&1 || true
\&	fi
\&	for netdev in /sys/class/net/*; do
\&		iface=${netdev##*/}
\&		is_wireless "$iface" || continue
\&		printf 'Starting wpa_supplicant on %s\\n' "$iface"
\&		/bin/ifconfig "$iface" up >/dev/null 2>&1 || true
\&		/sbin/wpa_supplicant -B -D nl80211 -i "$iface" \\
\&		    -c /etc/wpa_supplicant.conf >/dev/null 2>&1 || true
\&	done
\&fi
\&
\&if [ "$firewall_ok" = 1 ] && [ "${CORE7_NETWORK:-1}" = 1 ] &&
\&    [ -x /bin/dhcp ]; then
\&	for netdev in /sys/class/net/*; do
\&		iface=${netdev##*/}
\&		case "$iface" in
\&		lo|sit*) continue ;;
\&		esac
\&		printf 'Starting DHCP on %s\\n' "$iface"
\&		/bin/ifconfig "$iface" up >/dev/null 2>&1 || true
\&		if is_wireless "$iface" && [ -x /sbin/iw ]; then
\&			# Association can take several seconds; do not delay the
\&			# console while waiting for an AP.
\&			(
\&				waited=0
\&				while [ "$waited" -lt 30 ]; do
\&					/sbin/iw dev "$iface" link 2>/dev/null |
\&					    grep -q '^Connected to' && break
\&					/bin/sleep 1
\&					waited=$((waited + 1))
\&				done
\&				exec /bin/dhcp -q -f -t 3 -T 1 -n -i "$iface"
\&			) >/dev/null 2>&1 &
\&		else
\&			/bin/sleep 1
\&			# Obtain the first lease synchronously: a background worker
\&			# dies with the rc session on some kernels, leaving the
\&			# interface unconfigured.  -n bounds an unplugged NIC to a
\&			# few seconds instead of blocking boot indefinitely.
\&			/bin/dhcp -q -f -t 3 -T 1 -n -i "$iface" \\
\&			    >/dev/null 2>&1 || true
\&		fi
\&	done
\&fi
\&
\&if [ "$firewall_ok" = 1 ] && [ "${CORE7_NTP:-1}" = 1 ] && [ -x /bin/sntp ]; then
\&	(
\&		/bin/sleep 5
\&		attempt=0
\&		synced=0
\&		while [ "$attempt" -lt 6 ]; do
\&			/bin/sntp -s -q \\
\&			    "${CORE7_NTP_SERVER:-pool.ntp.org}" && {
\&				synced=1
\&				break
\&			}
\&			/bin/sleep 5
\&			attempt=$((attempt + 1))
\&		done
\&		if [ "$synced" = 1 ]; then
\&			log_event 'ntp: synchronized'
\&		else
\&			log_event 'ntp: synchronization failed after retries'
\&		fi
\&	) >/dev/null 2>&1 &
\&fi

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: rootfs/sbin/core7-update"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# core7-update -- install a Core7 kernel/initramfs/module update on a running
\&# system and refresh the copy on the EFI System Partition.
\&#
\&#   core7-update vmlinuz [initramfs]
\&#   core7-update core7-update.tar.gz
\&#   core7-update https://example.invalid/core7-update.tar.gz
\&#
\&# A bundle is a tar archive containing vmlinuz, initramfs.img.gz and an
\&# optional lib/modules/<release> tree (produced by "make update-bundle").
\&set -eu
\&
\&usage()
\&{
\&	cat >&2 <<'EOF'
\&usage: core7-update <vmlinuz|bundle.tar.gz|URL> [initramfs]
\&EOF
\&	exit 2
\&}
\&
\&[ $# -ge 1 ] && [ $# -le 2 ] || usage
\&case "$1" in
\&-h|--help) usage ;;
\&esac
\&
\&SRC=$1
\&INITRD_SRC=${2:-}
\&TMPDIR=$(mktemp -d /tmp/core7-update.XXXXXX)
\&MNT="$TMPDIR/esp"
\&MOUNTED=0
\&PUBLIC_KEY=/etc/core7/update.pub
\&
\&cleanup()
\&{
\&	if [ "$MOUNTED" = 1 ]; then
\&		sync
\&		umount "$MNT" 2>/dev/null || true
\&	fi
\&	rm -rf "$TMPDIR"
\&}
\&trap cleanup EXIT HUP INT TERM
\&
\&fetch()
\&{
\&	src=$1
\&	out=$2
\&	case "$src" in
\&	http://*|https://*)
\&		if command -v curl >/dev/null 2>&1; then
\&			curl -fsSL -o "$out" "$src"
\&		elif command -v wget >/dev/null 2>&1; then
\&			wget -q -O "$out" "$src"
\&		else
\&			printf 'core7-update: curl or wget required for %s\\n' \\
\&			    "$src" >&2
\&			exit 1
\&		fi
\&		;;
\&	*)
\&		[ -f "$src" ] || {
\&			printf 'core7-update: file not found: %s\\n' "$src" >&2
\&			exit 1
\&		}
\&		cp -f "$src" "$out"
\&		;;
\&	esac
\&}
\&
\&verify_bundle()
\&{
\&	[ -f "$PAYLOAD/manifest" ] && [ -f "$PAYLOAD/manifest.sig" ] || {
\&		printf 'core7-update: signed manifest is missing from the bundle\\n' >&2
\&		exit 1
\&	}
\&	[ -r "$PUBLIC_KEY" ] || {
\&		printf 'core7-update: trusted update key is missing: %s\\n' "$PUBLIC_KEY" >&2
\&		exit 1
\&	}
\&	command -v openssl >/dev/null 2>&1 || {
\&		printf 'core7-update: openssl is required for signed updates\\n' >&2
\&		exit 1
\&	}
\&	openssl dgst -sha256 -verify "$PUBLIC_KEY" \\
\&	    -signature "$PAYLOAD/manifest.sig" "$PAYLOAD/manifest" \\
\&	    >/dev/null 2>&1 || {
\&		printf 'core7-update: bundle signature verification failed\\n' >&2
\&		exit 1
\&	}
\&	(
\&		cd "$PAYLOAD"
\&		sha256sum -c manifest >/dev/null
\&	) || {
\&		printf 'core7-update: bundle checksum verification failed\\n' >&2
\&		exit 1
\&	}
\&}
\&
\&find_esp()
\&{
\&	mkdir -p "$MNT"
\&	for dev in /dev/nvme*p1 /dev/mmcblk*p1 /dev/sd*1 /dev/vd*1 /dev/hd*1; do
\&		[ -b "$dev" ] || continue
\&		if mount -t vfat "$dev" "$MNT" 2>/dev/null; then
\&			if [ -f "$MNT/grub.cfg" ] && [ -d "$MNT/EFI/BOOT" ]; then
\&				MOUNTED=1
\&				printf '%s\\n' "$dev"
\&				return 0
\&			fi
\&			umount "$MNT" 2>/dev/null || true
\&		fi
\&	done
\&	return 1
\&}
\&
\&# Turn a bundle into a directory holding vmlinuz, initramfs.img.gz and
\&# lib/modules.  A plain kernel file is wrapped in the same layout.
\&PAYLOAD="$TMPDIR/payload"
\&mkdir -p "$PAYLOAD"
\&case "$SRC" in
\&*.tar.gz|*.tgz|*.tar.xz|*.tar)
\&	fetch "$SRC" "$TMPDIR/bundle"
\&	command -v tar >/dev/null 2>&1 || {
\&		printf 'core7-update: tar is required for a bundle\\n' >&2
\&		exit 1
\&	}
\&	tar -xaf "$TMPDIR/bundle" -C "$PAYLOAD"
\&	;;
\&*)
\&	if [ "${CORE7_ALLOW_UNSIGNED_UPDATE:-0}" != 1 ]; then
\&		printf 'core7-update: unsigned file updates are disabled; use a signed bundle\\n' >&2
\&		exit 1
\&	fi
\&	fetch "$SRC" "$PAYLOAD/vmlinuz"
\&	;;
\&esac
\&
\&case "$SRC" in
\&*.tar.gz|*.tgz|*.tar.xz|*.tar) verify_bundle ;;
\&esac
\&
\&[ -f "$PAYLOAD/vmlinuz" ] || {
\&	printf 'core7-update: bundle has no vmlinuz\\n' >&2
\&	exit 1
\&}
\&
\&if [ -n "$INITRD_SRC" ]; then
\&	fetch "$INITRD_SRC" "$PAYLOAD/initramfs.img.gz"
\&fi
\&
\&if [ ! -f "$PAYLOAD/initramfs.img.gz" ] && [ -f "$PAYLOAD/core7.initrd" ]; then
\&	mv -f "$PAYLOAD/core7.initrd" "$PAYLOAD/initramfs.img.gz"
\&fi
\&
\&# Install kernel modules from the bundle, if present, before the next boot.
\&if [ -d "$PAYLOAD/lib/modules" ]; then
\&	mkdir -p /lib/modules
\&	for release in "$PAYLOAD"/lib/modules/*; do
\&		[ -d "$release" ] || continue
\&		name=${release##*/}
\&		staged="/lib/modules/.${name}.new.$$"
\&		previous="/lib/modules/.${name}.previous"
\&		rm -rf "$staged" "$previous"
\&		cp -a "$release" "$staged"
\&		if [ -d "/lib/modules/$name" ]; then
\&			mv "/lib/modules/$name" "$previous"
\&		fi
\&		if ! mv "$staged" "/lib/modules/$name"; then
\&			[ -d "$previous" ] && mv "$previous" "/lib/modules/$name"
\&			printf 'core7-update: could not activate modules for %s\\n' "$name" >&2
\&			exit 1
\&		fi
\&		if command -v depmod >/dev/null 2>&1; then
\&			depmod "$name" >/dev/null 2>&1 || true
\&		fi
\&		printf 'core7-update: installed modules for %s\\n' "$name"
\&	done
\&fi
\&
\&ESP_DEV=$(find_esp) || {
\&	printf 'core7-update: could not locate Core7 EFI System Partition\\n' >&2
\&	exit 1
\&}
\&
\&[ -f "$MNT/vmlinuz" ] && cp -f "$MNT/vmlinuz" "$MNT/vmlinuz.bak"
\&cp -f "$PAYLOAD/vmlinuz" "$MNT/.vmlinuz.new.$$"
\&sync
\&mv -f "$MNT/.vmlinuz.new.$$" "$MNT/vmlinuz"
\&if [ -f "$PAYLOAD/initramfs.img.gz" ]; then
\&	[ -f "$MNT/core7.initrd" ] &&
\&	    cp -f "$MNT/core7.initrd" "$MNT/core7.initrd.bak"
\&	cp -f "$PAYLOAD/initramfs.img.gz" "$MNT/.core7.initrd.new.$$"
\&	sync
\&	mv -f "$MNT/.core7.initrd.new.$$" "$MNT/core7.initrd"
\&fi
\&
\&mkdir -p /boot
\&cp -f "$PAYLOAD/vmlinuz" /boot/vmlinuz
\&chmod 0644 /boot/vmlinuz
\&
\&sync
\&printf 'core7-update: updated %s (ESP %s) and /boot/vmlinuz\\n' \\
\&    "$ESP_DEV" "$MNT"

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: rootfs/sbin/core7wifi"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# core7wifi -- small front-end for iw(8), wpa_supplicant(8) and wpa_cli(8).
\&set -eu
\&
\&CONF=${CORE7_WPA_CONF:-/etc/wpa_supplicant.conf}
\&CTRL=${CORE7_WPA_CTRL:-/run/wpa_supplicant}
\&
\&usage()
\&{
\&	cat <<'EOF'
\&usage: core7wifi <command>
\&
\&  list                 list wireless interfaces
\&  scan                 scan for access points
\&  status               show association and address state
\&  connect SSID [PASS]  add a network block, (re)start the supplicant and DHCP
\&  restart              restart the supplicant and DHCP
\&  disconnect           stop the supplicant
\&EOF
\&	exit 2
\&}
\&
\&find_iface()
\&{
\&	for dev in /sys/class/net/*; do
\&		iface=${dev##*/}
\&		if [ -d "$dev/wireless" ] || [ -d "$dev/phy80211" ]; then
\&			printf '%s\\n' "$iface"
\&			return 0
\&		fi
\&	done
\&	return 1
\&}
\&
\&require()
\&{
\&	command -v "$1" >/dev/null 2>&1 || {
\&		printf 'core7wifi: %s is not available\\n' "$1" >&2
\&		exit 1
\&	}
\&}
\&
\&start()
\&{
\&	iface=$1
\&	require wpa_supplicant
\&	[ -f "$CONF" ] || {
\&		printf 'core7wifi: missing %s\\n' "$CONF" >&2
\&		exit 1
\&	}
\&	mkdir -p "$CTRL"
\&	ifconfig "$iface" up 2>/dev/null || true
\&	if command -v killall >/dev/null 2>&1; then
\&		killall wpa_supplicant 2>/dev/null || true
\&	fi
\&	sleep 1
\&	wpa_supplicant -B -D nl80211 -i "$iface" -c "$CONF" >/dev/null 2>&1 || {
\&		printf 'core7wifi: wpa_supplicant failed to start on %s\\n' \\
\&		    "$iface" >&2
\&		exit 1
\&	}
\&	if command -v iw >/dev/null 2>&1; then
\&		i=0
\&		while [ "$i" -lt 30 ]; do
\&			iw dev "$iface" link 2>/dev/null |
\&			    grep -q '^Connected to' && break
\&			sleep 1
\&			i=$((i + 1))
\&		done
\&	fi
\&	if command -v dhcp >/dev/null 2>&1; then
\&		dhcp -f -i "$iface" >/dev/null 2>&1 || true
\&	fi
\&}
\&
\&cmd=${1:-}
\&[ -n "$cmd" ] || usage
\&shift || true
\&
\&case "$cmd" in
\&list)
\&	for dev in /sys/class/net/*; do
\&		iface=${dev##*/}
\&		if [ -d "$dev/wireless" ] || [ -d "$dev/phy80211" ]; then
\&			printf '%s\\n' "$iface"
\&		fi
\&	done
\&	;;
\&scan)
\&	require iw
\&	iface=$(find_iface) || {
\&		printf 'core7wifi: no wireless interface found\\n' >&2
\&		exit 1
\&	}
\&	ifconfig "$iface" up 2>/dev/null || true
\&	iw dev "$iface" scan
\&	;;
\&status)
\&	iface=$(find_iface) || {
\&		printf 'core7wifi: no wireless interface found\\n' >&2
\&		exit 1
\&	}
\&	if command -v iw >/dev/null 2>&1; then
\&		iw dev "$iface" link || true
\&	fi
\&	ifconfig "$iface" 2>/dev/null || true
\&	;;
\&connect)
\&	ssid=${1:-}
\&	[ -n "$ssid" ] || usage
\&	pass=${2:-}
\&	require wpa_passphrase
\&	iface=$(find_iface) || {
\&		printf 'core7wifi: no wireless interface found\\n' >&2
\&		exit 1
\&	}
\&	[ -f "$CONF" ] || : >"$CONF"
\&	if [ -z "$pass" ]; then
\&		printf 'Passphrase for %s (empty for an open network): ' "$ssid"
\&		IFS= read -r pass
\&	fi
\&	if [ -z "$pass" ]; then
\&		printf '\\nnetwork={\\n\\tssid="%s"\\n\\tkey_mgmt=NONE\\n}\\n' \\
\&		    "$ssid" >>"$CONF"
\&	else
\&		tmp=$(mktemp "${TMPDIR:-/tmp}/core7wifi.XXXXXX")
\&		trap 'rm -f "$tmp"' EXIT HUP INT TERM
\&		wpa_passphrase "$ssid" "$pass" >"$tmp"
\&		cat "$tmp" >>"$CONF"
\&		rm -f "$tmp"
\&		trap - EXIT HUP INT TERM
\&	fi
\&	printf 'core7wifi: saved network %s; connecting\\n' "$ssid"
\&	start "$iface"
\&	;;
\&restart)
\&	iface=$(find_iface) || {
\&		printf 'core7wifi: no wireless interface found\\n' >&2
\&		exit 1
\&	}
\&	start "$iface"
\&	;;
\&disconnect)
\&	if command -v killall >/dev/null 2>&1; then
\&		killall wpa_supplicant 2>/dev/null || true
\&	fi
\&	;;
\&*)
\&	usage
\&	;;
\&esac

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: rootfs/sbin/core7-installer"
.ft CR
.ps 7
.vs 8
.nf
\&#!/bin/sh
\&# Core7's OpenBSD-style installer front end.
\&set -u
\&
\&SOURCE=${CORE7_INSTALL_SOURCE:-/packages}
\&TARGET=${CORE7_INSTALL_TARGET:-/mnt}
\&ROOTFS_IMAGE=${CORE7_ROOTFS_IMAGE:-$SOURCE/core7-rootfs.ext4}
\&ESP_IMAGE=${CORE7_ESP_IMAGE:-$SOURCE/core7-esp.fat}
\&BIOS_BOOT_IMAGE=${CORE7_BIOS_BOOT_IMAGE:-$SOURCE/core7-bios-boot.img}
\&BIOS_CORE_IMAGE=${CORE7_BIOS_CORE_IMAGE:-$SOURCE/core7-bios-core.img}
\&BIOS_MAX_SECTORS=${CORE7_BIOS_MAX_SECTORS:-2048}
\&LIVE_DISK=
\&
\&printf '\\nCore7 installer\\n'
\&printf 'Package source: %s\\n' "$SOURCE"
\&printf 'Target root:   %s\\n\\n' "$TARGET"
\&printf 'Welcome to the Core7 installation program.\\n'
\&
\&install_packages()
\&{
\&	found=0
\&	/bin/mkdir -p "$TARGET"
\&	for package in "$SOURCE"/*.cpm; do
\&		[ -f "$package" ] || continue
\&		found=1
\&		printf 'Installing %s\\n' "$package"
\&		/usr/bin/cpm --root "$TARGET" install "$package" || return 1
\&	done
\&	if [ "$found" -eq 0 ]; then
\&		printf 'No .cpm packages found in %s\\n' "$SOURCE"
\&	else
\&		printf 'Package installation complete in %s\\n' "$TARGET"
\&	fi
\&}
\&
\&parent_disk()
\&{
\&	name=${1##*/}
\&	sys=/sys/class/block/$name
\&	[ -e "$sys" ] || return 1
\&	real=$(/bin/toybox readlink -f "$sys") || return 1
\&	[ -e "$sys/partition" ] && real=${real%/*}
\&	printf '%s\\n' "${real##*/}"
\&}
\&
\&disk_size_mb()
\&{
\&	name=${1##*/}
\&	sectors=$(cat "/sys/class/block/$name/size" 2>/dev/null) || return 1
\&	printf '%s\\n' $((sectors / 2048))
\&}
\&
\&disk_model()
\&{
\&	name=${1##*/}
\&	model=$(cat "/sys/class/block/$name/device/model" 2>/dev/null || true)
\&	printf '%s' "$model" | tr -s ' ' | sed 's/ *$//'
\&}
\&
\&list_disks()
\&{
\&	found=0
\&	for sys in /sys/block/*; do
\&		name=${sys##*/}
\&		case "$name" in
\&		loop*|ram*|sr*|fd*|md*|dm-*|zram*|nbd*)
\&			continue
\&			;;
\&		esac
\&		[ -f "$sys/size" ] || continue
\&		sectors=$(cat "$sys/size" 2>/dev/null) || continue
\&		[ "$sectors" -gt 0 ] || continue
\&		[ "$name" = "$LIVE_DISK" ] && continue
\&		printf '  /dev/%-10s %8s MiB  %s\\n' \\
\&			"$name" "$((sectors / 2048))" "$(disk_model "$name")"
\&		found=1
\&	done
\&	[ "$found" -eq 1 ] || printf '  (no candidate disks found)\\n'
\&}
\&
\&partition_device()
\&{
\&	disk=$1
\&	part=$2
\&	case "$disk" in
\&	*[0-9]) printf '%sp%s\\n' "$disk" "$part" ;;
\&	*) printf '%s%s\\n' "$disk" "$part" ;;
\&	esac
\&}
\&
\&wait_for_device()
\&{
\&	device=$1
\&	tries=0
\&	while [ ! -b "$device" ] && [ "$tries" -lt 10 ]; do
\&		sleep 1
\&		tries=$((tries + 1))
\&	done
\&	[ -b "$device" ]
\&}
\&
\&disk_mounted()
\&{
\&	name=${1##*/}
\&	for part in /sys/class/block/$name/*; do
\&		[ -e "$part/partition" ] || continue
\&		p=${part##*/}
\&		if grep -q "^/dev/$p " /proc/mounts; then
\&			return 0
\&		fi
\&	done
\&	return 1
\&}
\&
\&unmount_disk()
\&{
\&	name=${1##*/}
\&	for part in /sys/class/block/$name/*; do
\&		[ -e "$part/partition" ] || continue
\&		p=${part##*/}
\&		umount "/dev/$p" >/dev/null 2>&1 || true
\&	done
\&	umount "$1" >/dev/null 2>&1 || true
\&}
\&
\&mount_installer_media()
\&{
\&	[ -f "$ROOTFS_IMAGE" ] && return 0
\&
\&	if [ -f /media/packages/core7-rootfs.ext4 ]; then
\&		live_dev=$(sed -n 's#^\\([^ ]*\\) /media .*#\\1#p' /proc/mounts |
\&		    head -n 1)
\&		[ -n "$live_dev" ] && LIVE_DISK=$(parent_disk "$live_dev")
\&		SOURCE=/media/packages
\&		ROOTFS_IMAGE=$SOURCE/core7-rootfs.ext4
\&		ESP_IMAGE=$SOURCE/core7-esp.fat
\&		BIOS_BOOT_IMAGE=$SOURCE/core7-bios-boot.img
\&		BIOS_CORE_IMAGE=$SOURCE/core7-bios-core.img
\&		return 0
\&	fi
\&
\&	/bin/mkdir -p /media
\&	for sys in /sys/block/*; do
\&		name=${sys##*/}
\&		case "$name" in
\&		loop*|ram*|fd*|md*|dm-*|zram*|nbd*)
\&			continue
\&			;;
\&		esac
\&		for dev in "/dev/$name" /dev/$name*; do
\&			[ -b "$dev" ] || continue
\&			/bin/mount -t iso9660 -o ro "$dev" /media \\
\&			    >/dev/null 2>&1 || continue
\&			if [ -f /media/packages/core7-rootfs.ext4 ]; then
\&				SOURCE=/media/packages
\&				ROOTFS_IMAGE=$SOURCE/core7-rootfs.ext4
\&				ESP_IMAGE=$SOURCE/core7-esp.fat
\&				BIOS_BOOT_IMAGE=$SOURCE/core7-bios-boot.img
\&				BIOS_CORE_IMAGE=$SOURCE/core7-bios-core.img
\&				LIVE_DISK=$(parent_disk "$dev")
\&				return 0
\&			fi
\&			/bin/umount /media >/dev/null 2>&1 || true
\&		done
\&	done
\&	return 1
\&}
\&
\&setup_accounts()
\&{
\&	[ -x /sbin/core7user ] || return 0
\&
\&	if [ -n "${CORE7_INSTALL_USER:-}" ]; then
\&		if ! /sbin/core7user --root "$TARGET" add \\
\&		    "$CORE7_INSTALL_USER"; then
\&			printf 'Could not create user %s.\\n' \\
\&			    "$CORE7_INSTALL_USER" >&2
\&			return 1
\&		fi
\&		if [ -n "${CORE7_INSTALL_PASSWORD:-}" ]; then
\&			CORE7_PASSWORD=$CORE7_INSTALL_PASSWORD \\
\&			    /sbin/core7user --root "$TARGET" passwd \\
\&			    "$CORE7_INSTALL_USER" || return 1
\&		fi
\&	fi
\&
\&	if [ -n "${CORE7_ROOT_PASSWORD:-}" ]; then
\&		CORE7_PASSWORD=$CORE7_ROOT_PASSWORD \\
\&		    /sbin/core7user --root "$TARGET" passwd root || return 1
\&		return 0
\&	fi
\&
\&	[ -t 0 ] || return 0
\&	printf '\\nAccount setup\\n'
\&	printf 'Set a root password now? [Y/n] '
\&	read -r answer || answer=y
\&	case "$answer" in
\&	[Nn]*) ;;
\&	*)
\&		/sbin/core7user --root "$TARGET" passwd root || return 1
\&		;;
\&	esac
\&
\&	printf 'Create an ordinary user? [y/N] '
\&	read -r answer || answer=n
\&	case "$answer" in
\&	[Yy]*)
\&		printf 'User name: '
\&		read -r username || return 1
\&		/sbin/core7user --root "$TARGET" add "$username" || return 1
\&		/sbin/core7user --root "$TARGET" passwd "$username" || return 1
\&		;;
\&	esac
\&	return 0
\&}
\&
\&install_disk()
\&{
\&	disk=${CORE7_INSTALL_DISK:-}
\&	answer=
\&
\&	mount_installer_media || true
\&	[ -f "$ROOTFS_IMAGE" ] || {
\&		printf 'Missing persistent root image: %s\\n' \\
\&			"$ROOTFS_IMAGE" >&2
\&		return 1
\&	}
\&	[ -f "$ESP_IMAGE" ] || {
\&		printf 'Missing EFI System Partition image: %s\\n' \\
\&			"$ESP_IMAGE" >&2
\&		return 1
\&	}
\&
\&	if [ -z "$disk" ]; then
\&		printf '\\nAvailable disks:\\n'
\&		list_disks
\&		printf '\\nDisk device (for example /dev/sda or /dev/nvme0n1): '
\&		read -r disk || return 1
\&	fi
\&	case "$disk" in
\&	/dev/*) : ;;
\&	*)
\&		printf 'The disk must be an absolute /dev path.\\n' >&2
\&		return 1
\&		;;
\&	esac
\&	[ -b "$disk" ] || {
\&		printf 'Not a block device: %s\\n' "$disk" >&2
\&		return 1
\&	}
\&	[ -e "/sys/class/block/${disk##*/}/partition" ] && {
\&		printf '%s is a partition, not a whole disk.\\n' "$disk" >&2
\&		return 1
\&	}
\&	if [ -n "$LIVE_DISK" ] &&
\&	    [ "$(parent_disk "$disk")" = "$LIVE_DISK" ]; then
\&		printf '%s is the installer medium; choose another disk.\\n' \\
\&			"$disk" >&2
\&		return 1
\&	fi
\&
\&	disk_mb=$(disk_size_mb "$disk") || {
\&		printf 'Cannot read the size of %s.\\n' "$disk" >&2
\&		return 1
\&	}
\&	[ "$disk_mb" -ge 1024 ] || {
\&		printf '%s is too small (%s MiB); at least 1024 MiB is needed.\\n' \\
\&			"$disk" "$disk_mb" >&2
\&		return 1
\&	}
\&
\&	printf '\\nTarget disk: %s (%s MiB, %s)\\n' \\
\&		"$disk" "$disk_mb" "$(disk_model "$disk")"
\&	printf 'WARNING: this will erase the partition table and all data on %s.\\n' \\
\&		"$disk"
\&	printf 'Type ERASE-AND-INSTALL to continue: '
\&	read -r answer || return 1
\&	[ "$answer" = ERASE-AND-INSTALL ] || {
\&		printf 'Installation cancelled.\\n'
\&		return 1
\&	}
\&
\&	if disk_mounted "$disk"; then
\&		printf 'Unmounting partitions on %s...\\n' "$disk"
\&		unmount_disk "$disk"
\&	fi
\&	if disk_mounted "$disk"; then
\&		printf 'A partition on %s is still mounted; refusing to continue.\\n' \\
\&			"$disk" >&2
\&		return 1
\&	fi
\&
\&	printf 'Partitioning %s...\\n' "$disk"
\&	layout=$(/sbin/core7part --create-standard --esp-size 512 \\
\&	    --core7-sys-size fill --quiet "$disk") || {
\&		printf 'Partitioning %s failed.\\n' "$disk" >&2
\&		return 1
\&	}
\&	bios_start=$(printf '%s\\n' "$layout" |
\&	    sed -n 's/^CORE7_PART2_START=//p')
\&	root_start=$(printf '%s\\n' "$layout" |
\&	    sed -n 's/^CORE7_PART3_START=//p')
\&	[ -n "$bios_start" ] && [ -n "$root_start" ] || {
\&		printf 'The partitioner did not report the Core7 layout.\\n' >&2
\&		return 1
\&	}
\&
\&	partprobe "$disk" >/dev/null 2>&1 || true
\&	esp_device=$(partition_device "$disk" 1)
\&	root_device=$(partition_device "$disk" 3)
\&	wait_for_device "$esp_device" && wait_for_device "$root_device" || {
\&		printf 'Partition devices did not appear: %s %s\\n' \\
\&			"$esp_device" "$root_device" >&2
\&		return 1
\&	}
\&
\&	root_sectors=$(cat "/sys/class/block/${root_device##*/}/size" \\
\&	    2>/dev/null) || root_sectors=0
\&	root_bytes=$((root_sectors * 512))
\&	image_bytes=$(stat -c %s "$ROOTFS_IMAGE") || image_bytes=0
\&	[ "$root_bytes" -ge "$image_bytes" ] || {
\&		printf '%s is too small for the root image.\\n' \\
\&			"$root_device" >&2
\&		return 1
\&	}
\&
\&	printf 'Writing EFI System Partition to %s...\\n' "$esp_device"
\&	/bin/dd if="$ESP_IMAGE" of="$esp_device" bs=1M || return 1
\&	printf 'Writing Core7 ext4 root filesystem to %s...\\n' "$root_device"
\&	/bin/dd if="$ROOTFS_IMAGE" of="$root_device" bs=1M || return 1
\&
\&	if [ -f "$BIOS_BOOT_IMAGE" ] && [ -f "$BIOS_CORE_IMAGE" ]; then
\&		printf 'Installing the BIOS boot chain at LBA %s...\\n' \\
\&			"$bios_start"
\&		/sbin/core7bios "$disk" "$bios_start" "$BIOS_BOOT_IMAGE" \\
\&		    "$BIOS_CORE_IMAGE" "$BIOS_MAX_SECTORS" || {
\&			printf 'BIOS boot installation failed.\\n' >&2
\&			return 1
\&		}
\&	else
\&		printf 'BIOS boot payloads not found; the disk will be UEFI-only.\\n'
\&	fi
\&	/bin/sync
\&
\&	/bin/mkdir -p "$TARGET"
\&	if ! /bin/mount "$root_device" "$TARGET"; then
\&		printf 'Could not mount %s.\\n' "$root_device" >&2
\&		return 1
\&	fi
\&	if [ -x /sbin/core7resize ]; then
\&		printf 'Growing the root filesystem to fill %s...\\n' \\
\&			"$root_device"
\&		/sbin/core7resize "$TARGET" || \\
\&			printf 'Warning: could not grow the root filesystem.\\n' >&2
\&	fi
\&	setup_accounts || {
\&		printf 'Account setup failed.\\n' >&2
\&		/bin/umount "$TARGET" || true
\&		return 1
\&	}
\&	/bin/umount "$TARGET" || \\
\&		printf 'Warning: could not unmount %s.\\n' "$TARGET" >&2
\&	/bin/sync
\&
\&	printf '\\nInstallation complete. Remove the installer media and reboot.\\n'
\&	return 10
\&}
\&
\&if [ "${CORE7_NATIVE_INSTALLER:-0}" = 1 ]; then
\&	exec /bin/ksh /sbin/install
\&fi
\&
\&while :; do
\&	printf '\\n(I)nstall to disk, (U)pgrade packages, (A)utoinstall or (S)hell? '
\&	if ! read -r answer; then
\&		exit 0
\&	fi
\&
\&	case "$answer" in
\&	[Ii]*)
\&		install_disk
\&		status=$?
\&		[ "$status" -eq 10 ] && exit 10
\&		;;
\&	[Uu]*)
\&		install_packages || exit 1
\&		;;
\&	[Aa]*)
\&		if [ -n "${CORE7_INSTALL_DISK:-}" ]; then
\&			install_disk
\&			status=$?
\&			[ "$status" -eq 10 ] && exit 10
\&		else
\&			install_packages || exit 1
\&		fi
\&		;;
\&	[Ss]*)
\&		exit 0
\&		;;
\&	*)
\&		printf 'Choose I, U, A, or S\\n'
\&		;;
\&	esac
\&done

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: compat/README.md"
.ft CR
.ps 7
.vs 8
.nf
\&# core7 BSD compatibility layer
\&
\&`libbsdcompat.a` supplies the BSD/OpenBSD interfaces that musl 1.2.5 does
\&not provide.  Ported OpenBSD sources are compiled with this directory's
\&headers and linked against the static archive; no source patch is needed
\&for a program that only uses the interfaces listed below.
\&
\&## Using it
\&
\&Every ported translation unit is force-included with `bsd_compat.h` and
\&uses the compat include directory:
\&
\&```sh
\&${CORE7_ROOT}/toolchain/scripts/core7-cc \\
\&    -static -O2 -Wall -Wextra \\
\&    -I${CORE7_ROOT}/compat/include \\
\&    -include ${CORE7_ROOT}/compat/include/bsd_compat.h \\
\&    cat.c \\
\&    ${CORE7_ROOT}/build/libbsdcompat.a \\
\&    -o cat
\&```
\&
\&`-I` makes `<fts.h>`, `<vis.h>`, `<readpassphrase.h>` and the vendored
\&`<sys/queue.h>` / `<sys/tree.h>` resolve to this layer.  The archive must
\&come after the objects that use it.
\&
\&Build and test the layer on its own:
\&
\&```sh
\&make -C compat          # build/libbsdcompat.a
\&make -C compat check    # compat self-tests
\&```
\&
\&## Provided by compat
\&
\&| Header | Symbols | Source |
\&| --- | --- | --- |
\&| `<stdlib.h>` | `strtonum`, `mergesort`, `heapsort`, `recallocarray` | `strtonum.c`, `mergesort.c`, `heapsort.c`, `recallocarray.c` |
\&| `<stdlib.h>` | `arc4random`, `arc4random_buf`, `arc4random_uniform` | `arc4random.c` |
\&| `<string.h>` | `strmode`, `timingsafe_bcmp`, `timingsafe_memcmp` | `strmode.c`, `timingsafe_*.c` |
\&| `<stdio.h>` | `fparseln`, `fpurge`, `funopen` and `FPARSELN_*` | `fparseln.c`, `funopen.c` |
\&| `<unistd.h>` | `setmode`, `getmode`, `getprogname`, `setprogname`, `pledge`, `unveil`, `setproctitle`, `closefrom` | `setmode.c`, `getprogname.c`, `pledge.c`, `setproctitle.c`, `closefrom.c` |
\&| `<glob.h>` | `glob`, `globfree` and the BSD `GLOB_*` flags | `glob.c` |
\&| `<pwd.h>`, `<grp.h>` | `user_from_uid`, `group_from_gid`, `uid_from_user`, `gid_from_group` | `pwcache.c` |
\&| `<util.h>` | `getbsize` | `getbsize.c` |
\&| `<fts.h>` | `fts_open`, `fts_close`, `fts_read`, `fts_set`, `fts_children` | `fts.c` |
\&| `<vis.h>` | `vis`, `strvis`, `strnvis`, `stravis`, `strvisx`, `unvis`, `strunvis`, `strnunvis` | `vis.c`, `unvis.c` |
\&| `<readpassphrase.h>` | `readpassphrase` | `readpassphrase.c` |
\&| `<sys/queue.h>`, `<sys/tree.h>` | BSD list/tailq/tree macros | vendored upstream headers |
\&| `<sys/cdefs.h>` | `__BEGIN_DECLS`, `__dead`, `__unused`, `__packed`, `DEF_WEAK`, ... | `include/sys/cdefs.h` |
\&
\&`include/bsd_compat.h` also defines the OpenBSD typedefs (`u_char`,
\&`u_int`, ...), `ALIGN`/`ALIGNBYTES`, `DEFFILEMODE`, `S_ISTXT`, `nitems`,
\&the `timespec*` helpers and `TCSASOFT`.
\&
\&## Provided by musl (not redefined)
\&
\&`strlcpy`, `strlcat`, `reallocarray`, `getentropy`, `explicit_bzero`,
\&`strsep`, `memmem`, `strcasestr`, `strchrnul`, `qsort_r`, `getopt_long`,
\&`err`/`errx`/`warn`/`warnx`, `fgetln`, `getline`, `asprintf`, `vasprintf`.
\&
\&Defining these again would conflict with libc at link time, so the compat
\&archive deliberately omits them.
\&
\&## Deliberate stubs and limitations
\&
\&* `pledge(2)` / `unveil(2)` return success and enforce nothing.
\&  Seccomp-bpf and mount-namespace enforcement is planned for M9.
\&* `setproctitle()` only updates the 16-byte Linux `comm` name via
\&  `prctl(PR_SET_NAME)`; it cannot rewrite `argv[]`.
\&* `getprogname()` uses `setprogname()` when called, otherwise reads the
\&  first NUL-terminated field of `/proc/self/cmdline`.
\&* `getmntinfo()`, `statfs`/`statvfs` flag translation, `chflags(2)` and
\&  `<sys/file.h>` file flags are **not** provided yet.  Ports that need
\&  them (for example `ls -o`) must be patched or extended.
\&* `arc4random()` is implemented directly on `getentropy(2)` instead of
\&  vendoring the OpenBSD ChaCha state machine.  Linux `getentropy` is
\&  cheap and fork-safe, so no per-process reseed state is required.
\&* `<glob.h>` and `glob(3)` come from OpenBSD.  The compat header and
\&  implementation take precedence over musl's smaller `glob_t`, so programs
\&  built against this layer see the BSD flags (`GLOB_QUOTE`, `GLOB_BRACE`,
\&  `GLOB_NOMAGIC`, `GLOB_MAGCHAR`, ...).  Statically linked core7 programs
\&  are the only consumers of the symbol.
\&* `funopen(3)` is a small core7 shim over musl's `fopencookie(3)`.
\&  `fpurge(3)` and `closefrom(3)` are declared here because musl does not
\&  declare them, even though the archive provides their implementations.
\&* `sys/tree.h` is the OpenBSD header, but the generated functions need
\&  `-Wno-null-pointer-arithmetic` on Clang; the compat Makefile sets it.
\&* Some musl headers (`bits/stat.h`, `mqueue.h`, `sys/msg.h`, `sys/shm.h`,
\&  `utmpx.h`, `netinet/ip_icmp.h`) use `__unused` as a member name.
\&  `bsd_compat.h` includes them before defining the `__unused` attribute.
\&
\&## Vendored upstream code
\&
\&`fts.c`, `fts.h`, `vis.c`, `vis.h`, `unvis.c`, `queue.h`, `tree.h`,
\&`glob.c`, `glob.h`, `charclass.h`,
\&`setmode.c`, `strmode.c`, `strtonum.c`, `getbsize.c`, `pwcache.c`,
\&`mergesort.c`, `heapsort.c`, `fparseln.c`, `readpassphrase.c`,
\&`timingsafe_bcmp.c` and `timingsafe_memcmp.c` are OpenBSD/NetBSD sources.
\&Their copyright and licence headers are preserved verbatim.  Local
\&changes are limited to Linux/musl portability:
\&
\&* `d_namlen` replaced with `strlen(d_name)` (Linux `struct dirent` has no
\&  `d_namlen`).
\&* `__pledge_open` replaced with `open`, and `VSTATUS` guarded with
\&  `#ifdef VSTATUS`.
\&* `#include "util.h"` removed from `fparseln.c`; its flags are declared
\&  by `bsd_compat.h`.
\&* The `getpass()` wrapper in `readpassphrase.c` was removed because musl
\&  already exports `getpass`; keeping it would shadow libc.
\&* `__unused` / `DEF_WEAK` / `__FBSDID` compatibility comes from
\&  `include/sys/cdefs.h` rather than editing each file.
\&* `fts.h`, `vis.h` and `readpassphrase.h` include the musl headers that
\&  provide `size_t`, `ssize_t` and `struct stat`; OpenBSD gets these from
\&  its own `<sys/types.h>` included earlier by most programs.
\&
\&## Tests
\&
\&`compat/tests/compat_test.c` exercises `strtonum`, the random API,
\&`strmode`, `recallocarray`, timing-safe comparisons, `fparseln`,
\&`setmode`/`getmode`, `queue.h`, `tree.h`, `vis`/`unvis`, `fts`, the
\&sorting functions, `pwcache`, `getbsize` and the syscall stubs.  The
\&target is statically linked, so `make check` also proves that the archive
\&is self-contained against the core7 musl sysroot.

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: firmware/README.md"
.ft CR
.ps 7
.vs 8
.nf
\&# Core7 firmware staging
\&
\&Core7 does not redistribute vendor firmware blobs in the source tree. Before
\&building a hardware-specific image, place the firmware selected for that
\&machine under `firmware/staged/`, or point `CORE7_FIRMWARE_DIR` at a separate
\&licensed firmware directory:
\&
\&```sh
\&CORE7_FIRMWARE_DIR=/path/to/firmware make iso
\&```
\&
\&The contents are copied to `/lib/firmware` in the persistent ext4 root image.
\&The kernel must also contain the corresponding driver, either built in or as a
\&module loaded by the future hardware manager. Typical examples are:
\&
\&- `regulatory.db` for cfg80211 regulatory handling;
\&- `iwlwifi-*.ucode` for Intel Wi-Fi;
\&- `rtl_nic/` and `rtw88/` firmware for supported Realtek devices;
\&- vendor GPU firmware where the selected DRM driver requires it.
\&
\&Do not copy a host's complete `/lib/firmware` directory without checking its
\&licensing and size. The exact Wi-Fi and GPU set should be selected after
\&collecting `lspci -nnk`, `lsusb`, and `dmesg` from the target machine.

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v
.H2 "File: desktop/README.md"
.ft CR
.ps 7
.vs 8
.nf
\&# Core7 desktop stack
\&
\&The desktop is built in dependency order. The target C++ runtime comes first,
\&then libffi and Wayland, followed by GLib, Pango, Cairo, fontconfig, Mesa,
\&GTK's Wayland backend, a compositor, and finally Firefox.
\&
\&Build the current layers with:
\&
\&```sh
\&CORE7_LLVM_SOURCE=/path/to/llvm-project toolchain/build-runtimes.sh
\&scripts/build-libffi.sh
\&scripts/build-pcre2.sh
\&scripts/build-zlib.sh
\&scripts/build-glib.sh
\&scripts/build-wayland.sh
\&scripts/stage-desktop-runtime.sh
\&scripts/check-desktop-stack.sh
\&```
\&
\&The Wayland script uses the pinned source archive in `dist/` and installs the
\&target libraries, headers, and pkg-config metadata into the Core7 sysroot.
\&
\&Verified target layers currently include libc++/libc++abi/libunwind, libffi,
\&zlib, PCRE2, Wayland 1.26.0, and GLib 2.90.2. The runtime staging path is
\&implemented and `make desktop-check` verifies a target x86_64 binary against
\&GLib and Wayland. The remaining desktop work is font/rendering libraries,
\&GTK's Wayland backend, a compositor, and Firefox.
\&
\&GTK and Firefox are not considered complete until their target binaries link
\&against this sysroot and run in a Core7 hardware or QEMU desktop session.

.fi
.ft R
.ps 10
.vs 13
.sp 0.15v

