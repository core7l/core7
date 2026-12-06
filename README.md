core7
=====

Linux 6.6.21 + musl 1.2.5 + OpenBSD userland (x86_64).
Built with Clang/LLD. No glibc or GNU target binaries.

Directories:

  assets/     logos and mascot SVGs
  boot/       kernel image (vmlinuz)
  toolchain/  core7-cc wrappers and musl sysroot
  compat/     BSD -> musl compatibility layer
  src/        init, sbin, and the core7-cpm package-manager submodule
  ports/      upstream OpenBSD programs built against compat/
  vendor/     fetched upstream source (not tracked)
  dist/       downloaded upstream archives (not tracked)
  rootfs/     target filesystem tree
  scripts/    initramfs, qemu and upstream sync helpers

Usage:

  make check
  scripts/sync-openbsd.sh        # fetch upstream sources for ports/
  scripts/sync-fastfetch.sh      # fetch fastfetch for ports/fastfetch
  make ports                    # build every synced port
  make kernel                   # build Linux 6.6.21 and install its modules
  make kernel-profile           # audit the embedded kernel config
  make shell                    # build/install oksh and csh as /bin/sh, /bin/csh
  make -C ports/fastfetch check # build the Core7 fetch program
  scripts/sync-openbsd-installer.sh
  make installer                # install upstream OpenBSD installer scripts
  make -C ports/cat check
  make cpm                      # build host and static target cpm
  make -C src/pkg check
  make packages                 # build packages in a temporary/local repo
  make release CPM_VERSION=7.6-3  # publish packages as a GitHub Release
  make install-packages         # install the port packages into rootfs
  make iso                      # build a hybrid BIOS/UEFI installer ISO
  make disk-image               # build a UEFI/GPT/ext4 raw disk image
  QEMU_INSTALLER=1 make run     # boot the OpenBSD-style package installer
  . ./env.sh
  make run

Package manager:

  cpm stores installed manifests in /var/db/cpm/installed and treats
  /var/cache/cpm/packages as disposable archive cache. `make release` builds
  packages in /tmp, creates SHA256SUMS and uploads INDEX plus all .cpm files
  to the core7-packages GitHub Release. See src/pkg/README.md for the format.

Boot image:

  The initramfs contains the upstream oksh shell, linked as `/bin/ksh` and
  `/bin/sh`, the upstream OpenBSD `csh`, and the upstream OpenBSD `install.sub`,
  `install.md`, and `dot.profile` sources. `/sbin/core7-installer` keeps
  OpenBSD's Install/Upgrade/Autoinstall/Shell entry flow for Core7 packages.
  Set `CORE7_NATIVE_INSTALLER=1` to enter the upstream disk installer directly;
  that path requires the OpenBSD disk/network utility set in the ramdisk.

  The base rootfs also carries `/etc/passwd`, `/etc/group`, `/etc/hosts`,
  `/etc/hostname`, `/etc/motd`, `/etc/shells`, and csh startup files. The
  default login shell is `/bin/sh`; run `csh` for the C shell.

Hardware installer:

  `make iso` creates `build/core7-installer.iso`, a hybrid BIOS/UEFI image.
  The installer mounts its ISO payload, creates a GPT layout with an EFI
  System Partition and a `CORE7_SYS` ext4 root partition, then writes the
  prebuilt payloads to the selected disk. It erases the selected disk only
  after the exact `ERASE-AND-INSTALL` confirmation. `make disk-image` creates
  `build/core7-uefi.img` for QEMU or USB writing; verify the destination
  device before using `dd`.

  The installed kernel command line uses `core7.root=LABEL=CORE7_SYS`.
  PID 1 finds that ext4 label, moves `/proc`, `/sys`, `/dev`, `/run`, and
  `/tmp` into the persistent root, then re-executes `/init`. The installed
  root also carries `/etc/fstab` with the same label.

  `make kernel-profile` validates that the checked-in kernel is an x86_64
  bzImage with an EFI stub. Set `CORE7_KERNEL_CONFIG` to audit the complete
  source-build `.config` against
  `kernel/profiles/x86_64-uefi-generic.fragment`. Firmware is staged
  explicitly through `CORE7_FIRMWARE_DIR`; see `firmware/README.md`.
  To boot the persistent-root disk image in QEMU:

  ```sh
  QEMU_DISK=build/core7-uefi.img \
  QEMU_BIOS=/usr/share/qemu/edk2-x86_64-code.fd make run
  ```

  Split EDK2/OVMF `*-code.fd` firmware is mapped through pflash and its
  variable store is kept in `build/qemu-uefi-vars.fd`; set `QEMU_VARS` to use
  a different template. Without `QEMU_DISK`, `make run` boots the host-built
  kernel and initramfs only. The kernel build requires the host `elfutils`
  development headers because Linux `objtool` uses libelf.

The package manager is developed independently at:
  https://github.com/core7l/core7-cpm

The public binary package repository is:
  https://github.com/core7l/core7-packages
