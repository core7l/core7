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
  make -C ports/cat check
  make cpm                      # build host and static target cpm
  make -C src/pkg check
  make packages                 # package every port under dist/cpm/repo
  make install-packages         # install the port packages into rootfs
  . ./env.sh
  make run

Package manager:

  cpm stores installed manifests in /var/db/cpm/installed and treats
  /var/cache/cpm/packages as disposable archive cache. The build repository
  is dist/cpm/repo and is ignored because it is generated output. See
  src/pkg/README.md for the format and storage rationale.

The package manager is developed independently at:
  https://github.com/core7l/core7-cpm

The public binary package repository is:
  https://github.com/core7l/core7-packages
