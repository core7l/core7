# Core7 kernel

Core7 builds Linux 6.6.21 from the pinned source in `vendor/linux/6.6.21`
(fetched by `scripts/sync-linux.sh`).  The full generated configuration lives
in `kernel/configs/x86_64-hardware.config`; the deltas over
`x86_64_defconfig` are recorded in `kernel/configs/x86_64-hardware.fragment`.

## Build

```sh
scripts/sync-linux.sh          # fetch vendor/linux/6.6.21
make kernel                    # build bzImage + modules_install into rootfs
make initramfs                 # rebuild the boot image with storage/HID modules
```

`make kernel` installs the kernel to `boot/vmlinuz` and the modules to
`rootfs/lib/modules/6.6.21/`.  It runs the host `depmod` as well, so the
persistent root and the initramfs both get a valid `modules.dep`.

Regenerate the checked-in `.config` after changing the fragment:

```sh
make kernel-config
```

## Host requirements

The kernel build needs a normal kernel toolchain (`gcc`, `make`, `flex`,
`bison`, `bc`, `perl`, `openssl`) plus the `libelf` development headers for
`objtool` (`elfutils-devel` on most distributions).  If the headers are not in
the default search path, point the build at them:

```sh
export CORE7_LIBELF_INCLUDE=/path/to/elfutils/include
export CORE7_LIBELF_LIBDIR=/path/to/elfutils/lib
export CORE7_LIBELF_LIBS="-L$CORE7_LIBELF_LIBDIR -lelf -lzstd -lz"
make kernel
```

`scripts/build-linux.sh` also accepts a staged tree under
`build/host/elfutils/usr` (headers in `include/`, `libelf.a` in `lib/`).
`scripts/host-pkg-config` is the small `pkg-config` shim used for that case.

The checked-in config sets `CONFIG_WERROR=n` so compilers newer than the
6.6.21 release (for example GCC 14's `calloc-transposed-args` diagnostic in
btrfs) produce warnings instead of breaking the build.  Upstream sources are
never patched.

## Hardware coverage

The profile keeps the boot path self-contained:

- built in: EFI stub, GPT/FAT/ext4, AHCI/SATA, SCSI disk, USB host controllers,
  simple framebuffer console, e1000/e1000e, ACPI battery/thermal/fan, RTC;
- modules in the initramfs: NVMe, USB storage/UAS, virtio block, HID and USB
  HID;
- modules in the persistent root: Wi-Fi (Intel, Realtek, Qualcomm, MediaTek),
  Intel/AMD/NVIDIA DRM, HDA/USB audio, webcams, Bluetooth, XFS/Btrfs/exFAT/NTFS.

`modprobe` and `depmod` are built from `src/modutils` and installed to
`/sbin`.  The initramfs includes `/sbin/modprobe` plus the storage and HID
module trees, and `/init` loads them before the root pivot.

## Validation

`make kernel-profile` reads the `.config` embedded through `CONFIG_IKCONFIG`
and checks it against `kernel/profiles/x86_64-uefi-generic.fragment`.  The
`CONFIG_IKCONFIG_PROC` option also exposes `/proc/config.gz` on the running
system.

Vendor firmware is still staged separately; see `firmware/README.md`.
