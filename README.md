core7
=====

Linux 6.6.21 + musl 1.2.5 + OpenBSD userland (x86_64).
Built with Clang/LLD. No glibc or GNU target binaries.

Directories:

  assets/     logos and mascot SVGs
  boot/       kernel image (vmlinuz)
  toolchain/  core7-cc wrappers and musl sysroot
  compat/     BSD -> musl compatibility layer
  src/        init, sbin, installer helpers, and the core7-cpm submodule
  ports/      upstream OpenBSD programs built against compat/
  vendor/     fetched upstream source (not tracked)
  dist/       downloaded upstream archives (not tracked)
  rootfs/     target filesystem tree
  scripts/    initramfs, qemu and upstream sync helpers

Usage:

  make check
  scripts/sync-openbsd.sh        # fetch upstream sources for ports/
  scripts/sync-fastfetch.sh      # fetch fastfetch for ports/fastfetch
  make sources                   # fetch pinned network/TLS/SSH/audio sources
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
  make bios-image               # build the GRUB BIOS boot payloads
  make iso                      # build a hybrid BIOS/UEFI installer ISO
  make disk-image               # build a hybrid BIOS/UEFI raw disk image
  make checksums                # write SHA256SUMS for the built images
  QEMU_INSTALLER=1 make run     # boot the OpenBSD-style package installer
  . ./env.sh
  make run

Package manager:

  cpm stores installed manifests in /var/db/cpm/installed and treats
  /var/cache/cpm/packages as disposable archive cache. `make release` builds
  packages in /tmp, creates SHA256SUMS and uploads INDEX plus all .cpm files
  to the core7-packages GitHub Release. See src/pkg/README.md for the format.

Reproducibility:

  Every fetched source tree is pinned by URL, release/commit and SHA-256.
  `make sources` fetches the network, TLS, SSH, firewall, Wi-Fi and audio
  ports; the OpenBSD, Toybox, Linux and fastfetch trees use the existing
  scripts/sync-*.sh helpers. `make check` reports any tree that is missing
  instead of silently skipping it. Vendor firmware is deliberately staged
  outside the repository; scripts/stage-firmware.sh writes a
  MANIFEST.sha256 so two staging trees can be compared before an image is
  released.

Security:

  `pledge()` now installs a seccomp-bpf filter for the promises that map to
  syscalls or syscall arguments (exec, proc, id, wpath/cpath, chown/fattr,
  inet/unix/route sockets, settime and module/mount operations). `unveil()`
  records paths and applies a Landlock ruleset when a program locks the veil
  with `unveil(NULL, NULL)`. Promises that depend on path contents (rpath,
  getpw, tty) remain advisory because seccomp cannot inspect string
  arguments; kernels without Landlock fall back to the old permissive
  behaviour.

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
  The installer scans `/sys/block` for whole disks, shows their size and
  model, and refuses to touch the medium it booted from. After the exact
  `ERASE-AND-INSTALL` confirmation it writes a GPT layout:

    p1  EFI System Partition (FAT32, label CORE7_EFI)
    p2  BIOS Boot partition
    p3  CORE7_SYS ext4 root, sized to the rest of the disk

  It writes the ESP payload, the root image, and the GRUB BIOS boot chain,
  then mounts the new root and grows the ext4 filesystem to fill p3 with
  `core7resize`. Both UEFI and legacy BIOS machines can boot the installed
  disk; the ESP fallback path is `\EFI\BOOT\BOOTX64.EFI` and the shared
  `/grub.cfg` on the FAT partition can be edited.

  `make disk-image` creates `build/core7-uefi.img`, a hybrid BIOS/UEFI raw
  image for QEMU or USB writing. Verify the destination device before using
  `dd`.

  The installed kernel command line uses `core7.root=LABEL=CORE7_SYS`.
  Keel, the Core7 init system, is PID 1. It finds that ext4 label, moves
  `/proc`, `/sys`, `/dev`, `/run`, and `/tmp` into the persistent root, then
  re-executes `/init` (a symlink to `/sbin/keel`). The installed root also
  carries `/etc/fstab` with the same label.

  The initramfs carries the NVMe, virtio-blk, USB storage/UAS, and HID
  modules needed to see a target disk. AHCI/SATA and the USB host
  controllers are built into the kernel.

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
