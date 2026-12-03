core7
=====

Linux 6.6.21 + musl 1.2.5 + OpenBSD userland (x86_64).
Built with Clang/LLD. No glibc or GNU target binaries.

Directories:

  assets/     logos and mascot SVGs
  boot/       kernel image (vmlinuz)
  toolchain/  core7-cc wrappers and musl sysroot
  compat/     BSD -> musl compatibility layer
  src/        init, sbin, pkg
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
  . ./env.sh
  make run
