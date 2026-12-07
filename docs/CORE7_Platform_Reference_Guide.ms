." Core7 Platform Reference and Operations Guide
." Render with: groff -ms -Tpdf CORE7_Platform_Reference_Guide.ms > CORE7_Platform_Reference_Guide.pdf
.nr PS 10
.nr VS 14
.nr PD 0.5v
.nr PO 0.75i
.nr LL 6.95i
.nr LT 6.95i
.nh
.ad l
.ds TITLE Core7 Platform Reference and Operations Guide
.ds REVISION Revision 2026-12-07
.ds H1 \f[B]18\s+2
.ds H2 \f[B]13\s+2
.de H1
.sp 1.2v
.ne 5
.ft B
.ps 17
.vs 20
\\$1
.ft R
.ps 10
.vs 14
.sp .4v
..
.de H2
.sp 0.9v
.ne 3
.ft B
.ps 12
.vs 15
\\$1
.ft R
.ps 10
.vs 14
.sp .2v
..
.de CODE
.ft B
.ps 9
.vs 11
\\$1
.br
.ft R
.ps 10
.vs 14
..
.de NOTE
.sp .4v
.in 0.15i
.ft B
\\$1
.ft R
.in 0
.sp .4v
..
.de ITEM
.ti 0.2i
\(bu  \\$1
..
.de FOOT
.sp 1v
.ft I
.ps 8
Core7 Platform Reference  |  \*[REVISION]
.ft R
.ps 10
..

.sp 5.0i
.ce 3
.ps 25
.ft B
CORE7
.ps 19
PLATFORM REFERENCE
AND OPERATIONS GUIDE
.ft R
.ps 10
.sp 1.2v
.ce 4
Build, boot, configure and maintain
a compact x86_64 Linux + musl system
with an OpenBSD-inspired userland.
.sp 1.4v
.ce 4
Engineering reference
\*[REVISION]
x86_64  |  Linux 6.6.21  |  musl 1.2.5  |  UEFI/GPT
.bp

.H1 "Document purpose"
This is the operational reference for Core7. It describes the repository interfaces that a developer, release engineer or system operator uses: Make targets, image layout, runtime configuration, network operations, security controls, update procedures and release checks.
.sp .5v
.ft B
Release status.
.ft R
Repository checks pass and a complete root filesystem image has been built. Physical-device certification remains a separate step for the target's exact Wi-Fi, graphics, audio and firmware combination.

.H2 "Contents"
.ITEM "1. System model"
.ITEM "2. Repository and image layout"
.ITEM "3. Build and verification workflow"
.ITEM "4. Boot and storage reference"
.ITEM "5. Network and Wi-Fi operations"
.ITEM "6. Accounts, SSH, TLS and firewall"
.ITEM "7. Kernel and ESP updates"
.ITEM "8. Hardware support matrix"
.ITEM "9. Troubleshooting and release checklist"

.H1 "1. System model"
Core7 is assembled from a Clang/LLD cross-toolchain, musl, selected OpenBSD utilities, Toybox, a native package manager and the Keel init system.
.sp .4v
.ft R
Firmware / UEFI or BIOS
        |
        v
Linux 6.6.21  ->  /init  ->  /sbin/keel (PID 1)
        |
        +-- proc, sysfs, devtmpfs, devpts, run, tmp
        +-- persistent root: LABEL=CORE7_SYS
        +-- /etc/rc: drivers, accounts, firewall, SSH, Wi-Fi, DHCP, NTP
        +-- getty/login on tty1 and serial console when available
.ft R
.sp .4v
.ft B
Build host.
.ft R
Receives pinned vendor sources and licensed firmware, builds target ports and produces bootable artifacts.
.ft B
Boot media.
.ft R
Contains the EFI payload, kernel, initramfs and installer data for UEFI or hybrid BIOS boot.
.ft B
Target system.
.ft R
Runs Keel as PID 1, pivots to CORE7_SYS, then starts login, network and base services.
.sp .4v
.ft B
Release boundary.
.ft R
Build and QEMU tests verify the software path. They do not replace a physical boot test with the intended laptop or mini-PC, especially for licensed firmware and device-specific graphics/audio behaviour.

.H1 "2. Repository and image layout"
.ft B
Makefile
.ft R
Top-level build, check, image, release and update-bundle entry points.
.ft B
kernel/configs/
.ft R
Hardware profile and fragment for storage, input, networking, wireless, GPU, MMC and netfilter support.
.ft B
ports/
.ft R
Target build recipes for base utilities and added services such as curl, Dropbear, nftables and wpa_supplicant.
.ft B
rootfs/etc/
.ft R
Runtime policy: boot script, CA trust, CPM repositories, firewall and Wi-Fi configuration.
.ft B
rootfs/sbin/
.ft R
Installer, Wi-Fi front-end, target updater, account utility and Keel init binary.
.ft B
scripts/
.ft R
Source synchronization, firmware staging, image generation, desktop staging and kernel profile checks.
.ft B
firmware/staged/
.ft R
Ignored build input containing locally supplied, licensed firmware. It is copied into the image but is not redistributed by the source tree.
.sp .5v
.ft B
Generated artifacts.
.ft R
.ITEM "build/core7-rootfs.ext4  —  make rootfs-image  —  persistent installed root filesystem"
.ITEM "build/initramfs.img.gz  —  make initramfs  —  early boot filesystem"
.ITEM "build/core7-update.tar.gz  —  make update-bundle  —  kernel, initramfs and modules"
.ITEM "build/core7-uefi.img  —  make disk-image  —  UEFI/GPT test or installation image"

.H1 "3. Build and verification workflow"
.H2 "Fast validation"
.CODE "make check"
This runs the toolchain and compatibility tests, CPM tests, native Core7 utilities, port checks, shell syntax validation, the kernel profile audit and the QEMU availability check.
.H2 "Build the complete root image"
.CODE "make rootfs-image"
The target installs the shell, account tools, networking stack, TLS/CA files, SSH, firewall, audio utilities, desktop runtime, kernel modules and staged firmware before creating the ext4 image.
.H2 "Build boot media"
.CODE "CORE7_FIRMWARE_SOURCE=/path/to/licensed/firmware make iso"
.CODE "make disk-image"
.CODE "make update-bundle"
.sp .3v
.ft B
Firmware input.
.ft R
Firmware is intentionally not tracked in Git. Set CORE7_FIRMWARE_SOURCE when the build host does not provide /lib/firmware or /usr/lib/firmware. A missing firmware tree fails staging instead of producing a misleadingly incomplete image.
.H2 "QEMU smoke test"
.CODE "QEMU_DISK=build/core7-uefi.img \\"
.CODE "  QEMU_BIOS=/path/to/OVMF_CODE.fd scripts/run-qemu.sh"

.H1 "4. Boot and storage reference"
.H2 "Keel initialization"
.ITEM "The kernel starts /init, a symlink to /sbin/keel."
.ITEM "Keel mounts early pseudo-filesystems and loads boot-critical storage/input modules when needed."
.ITEM "It locates the persistent filesystem by label CORE7_SYS and pivots into it."
.ITEM "/etc/rc configures kernel policy, network, firewall, SSH, Wi-Fi and NTP."
.ITEM "Keel supervises getty on the console and serial line when present."
.H2 "Storage profile"
The kernel profile includes built-in support for NVMe, SATA/AHCI, SCSI disk, USB storage/UAS, VirtIO block, xHCI and USB HID. MMC core, block, SDHCI and PCI support cover common eMMC, SD and internal card-reader paths.
.sp .3v
The installer uses a GPT layout with an EFI System Partition, a BIOS boot partition, a CORE7_SYS ext4 root and remaining data space. The updater refuses an ESP that does not look like a Core7 ESP.

.H1 "5. Network and Wi-Fi operations"
.H2 "Automatic boot behaviour"
When enabled, /etc/rc loads common Ethernet, Wi-Fi and audio modules, unblocks Wi-Fi, starts wpa_supplicant on detected wireless interfaces, waits for association and starts DHCP. It then runs bounded SNTP retries after the network worker starts.
.H2 "core7wifi reference"
.CODE "core7wifi list"
.CODE "core7wifi scan"
.CODE "core7wifi status"
.CODE "core7wifi connect SSID PASSPHRASE"
.CODE "core7wifi restart"
.CODE "core7wifi disconnect"
Configuration is stored in /etc/wpa_supplicant.conf. The tool uses iw, wpa_supplicant and Toybox-compatible killall; it does not require pkill.
.H2 "Runtime switches"
.ITEM "CORE7_WIFI=1       Enable automatic wireless supplicant startup."
.ITEM "CORE7_NETWORK=1   Enable DHCP workers for non-loopback interfaces."
.ITEM "CORE7_NTP_SERVER   SNTP server; default pool.ntp.org."

.H1 "6. Accounts, SSH, TLS and firewall"
.H2 "Accounts and console login"
The shipped root account is locked until the installer or first boot sets a password. The native utility handles account creation without shadow-utils:
.CODE "core7user passwd root"
.CODE "core7user add operator"
.CODE "core7user passwd operator"
.CODE "core7user list"
Toybox provides getty, login, passwd, useradd, userdel, groupadd, su and chroot.
.H2 "SSH"
Dropbear starts from /etc/rc, generates an Ed25519 host key when necessary and authenticates against the normal account database. Set CORE7_SSH=0 to disable automatic startup.
.H2 "HTTPS and CPM"
OpenSSL, curl and the Mozilla CA bundle are installed. CPM reads the first repository from /etc/cpm/repositories:
.CODE "cpm update"
.CODE "cpm install package-name"
Repository transport is configured for HTTPS. Repository signing and key rotation are release-hardening work beyond transport encryption.
.H2 "Firewall"
nftables and its kernel dependencies are included. The default policy is loaded from /etc/nftables.conf. Set CORE7_FIREWALL=0 to skip boot-time loading for controlled diagnostics.

.H1 "7. Kernel and ESP updates"
.H2 "Create a bundle"
.CODE "make update-bundle"
The bundle contains vmlinuz, initramfs.img.gz and the matching lib/modules/<release> tree.
.H2 "Install on a running target"
.CODE "core7-update /path/to/core7-update.tar.gz"
.CODE "core7-update https://example.org/releases/core7-update.tar.gz"
.CODE "core7-update /path/to/vmlinuz /path/to/initramfs.img.gz"
core7-update installs modules, runs depmod when available, backs up the existing ESP kernel/initramfs, updates the ESP and refreshes /boot/vmlinuz. It accepts only a vfat partition containing both grub.cfg and EFI/BOOT.
.sp .3v
.ft B
Operational rule.
.ft R
Keep a known-good boot bundle and verify the target disk before updating. The updater is deliberately conservative about ambiguous partitions.

.H1 "8. Hardware support matrix"
.ft B
NVMe, SATA, USB, VirtIO.
.ft R
Boot-critical kernel drivers are built in. Release proof: boot the generated media on the intended device.
.ft B
MMC/eMMC/SD.
.ft R
MMC, SDHCI, block and PCI support are enabled. Release proof: read/write test on the actual controller.
.ft B
Intel Wi-Fi.
.ft R
iwlwifi driver and staged firmware path. Release proof: association, DHCP, DNS and suspend/resume.
.ft B
Realtek / MediaTek / Atheros Wi-Fi.
.ft R
Kernel families, iw, wpa_supplicant and firmware staging. Release proof: test each exact chipset and firmware revision.
.ft B
Intel / AMD GPU.
.ft R
i915, amdgpu and related firmware families staged. Release proof: display, compositor/Wayland and resume test.
.ft B
Bluetooth.
.ft R
Kernel Bluetooth stack and vendor firmware families staged. Release proof: pairing and reconnect test.
.ft B
Audio.
.ft R
ALSA library, utilities and common kernel modules included. Release proof: playback, capture and volume-control test.

.H1 "9. Troubleshooting and release checklist"
.H2 "Firmware is missing"
.CODE "CORE7_FIRMWARE_SOURCE=/path/to/licensed/firmware make firmware"
.CODE "find firmware/staged -maxdepth 2 -type f | head"
Confirm that the source includes driver-specific files and regulatory.db. The staging directory is ignored and must be supplied again on a clean build host.
.H2 "Wi-Fi does not associate"
.ITEM "Run core7wifi list and confirm that the interface exists."
.ITEM "Run core7wifi scan and check rfkill state."
.ITEM "Check the matching firmware directory and kernel module in /lib/firmware and /lib/modules."
.ITEM "Use core7wifi status after association and inspect DHCP separately."
.H2 "Before physical release"
.ITEM "Run make check and build the final kernel/image from the same revision."
.ITEM "Verify the firmware source and inspect the generated image's /lib/firmware."
.ITEM "Boot UEFI and BIOS paths from spare media; verify keyboard, display and root detection."
.ITEM "Test storage, Wi-Fi, DHCP/DNS, SSH, HTTPS, firewall, NTP, audio and reboot."
.ITEM "Keep the release checksum and a rollback kernel/update bundle."
.sp .4v
.ft B
Current repository verification.
.ft R
make check passes, make rootfs-image produces the ext4 image, and the image contains the staged firmware tree, CA bundle, CPM repository configuration, nftables configuration and network management tools.
.FOOT
