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
  make ports                    # build every synced port
  make shell                    # build/install upstream oksh as /bin/sh
  make -C ports/cat check
  make cpm                      # build host and static target cpm
  make -C src/pkg check
  make packages                 # build packages in a temporary/local repo
  make release CPM_VERSION=7.6-1  # publish packages as a GitHub Release
  make install-packages         # install the port packages into rootfs
  QEMU_INSTALLER=1 make run     # boot the OpenBSD-style package installer
  . ./env.sh
  make run

Package manager:

  cpm stores installed manifests in /var/db/cpm/installed and treats
  /var/cache/cpm/packages as disposable archive cache. `make release` builds
  packages in /tmp, creates SHA256SUMS and uploads INDEX plus all .cpm files
  to the core7-packages GitHub Release. See src/pkg/README.md for the format.

Boot image:

  The initramfs contains the upstream oksh shell, `/etc/rc`, `/etc/profile`,
  cpm, and a small installer at `/sbin/core7-installer`. With
  `QEMU_INSTALLER=1`, the installer can install local `.cpm` archives from
  `/packages` into `/mnt`; disk partitioning and network setup are intentionally
  separate follow-up layers.

The package manager is developed independently at:
  https://github.com/core7l/core7-cpm

The public binary package repository is:
  https://github.com/core7l/core7-packages
