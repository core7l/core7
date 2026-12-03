# Core7 kernel hardware profiles

The checked-in `boot/vmlinuz` is the current x86_64 test kernel. The generic
UEFI profile in `profiles/x86_64-uefi-generic.fragment` records the minimum
built-in support needed before userspace starts: EFI boot, GPT/FAT/ext4,
NVMe/SATA storage, common wired Ethernet, USB input, and simple DRM console.

Validate a kernel image with:

```sh
make kernel-profile
```

For a source build, also provide the kernel's complete generated `.config`:

```sh
CORE7_KERNEL_CONFIG=/path/to/linux/.config make kernel-profile
```

The profile intentionally does not pretend to solve Wi-Fi or GPU firmware.
Those are hardware-specific and are selected through `firmware/` after the
target machine's PCI/USB IDs are known.
