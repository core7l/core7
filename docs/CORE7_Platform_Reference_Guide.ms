." Core7 platform reference
." Render with: groff -ms -Tpdf CORE7_Platform_Reference_Guide.ms > CORE7_Platform_Reference_Guide.pdf
.nr PS 10
.nr VS 14
.nr PD 0.45v
.nr PO 0.78i
.nr LL 6.9i
.nr LT 6.9i
.nh
.ad l
.ds REVISION Revision 2026-12-07
.de CODE
.sp .22v
.ft B
.ps 9
.vs 11
\\$1
.br
.ft R
.ps 10
.vs 14
.sp .22v
..
.de FOOT
.sp 1v
.ft I
.ps 8
Core7  |  \*[REVISION]
.ft R
.ps 10
..

.sp 5.2i
.ce 1
.ps 30
.ft B
CORE7
.ft R
.ps 10
.sp 1.1v
.ce 4
Platform reference
x86_64 Linux + musl
Linux 6.6.21  |  musl 1.2.5  |  UEFI/GPT
\*[REVISION]
.bp

Core7 is a compact x86_64 Linux system built around musl, a Clang/LLD cross-toolchain, selected OpenBSD utilities, Toybox, a small native package manager and the Keel init process. The repository is deliberately structured around ordinary build targets and files that can be inspected without a service manager or a distribution-specific packaging layer. The target image contains an initramfs, a persistent ext4 root filesystem labelled CORE7_SYS, an EFI payload and the runtime configuration under rootfs/etc.

The boot path is straightforward. The kernel starts /init, which is a symlink to /sbin/keel. Keel mounts proc, sysfs, devtmpfs, devpts and the runtime filesystems, loads the storage and input support needed by the machine, finds the CORE7_SYS filesystem and pivots into it. The target's /etc/rc then applies the network, firewall, account, SSH, wireless and time configuration before Keel starts console getty processes.

The kernel profile treats NVMe, SATA/AHCI, SCSI disk, USB storage and UAS, VirtIO block, xHCI, USB HID and MMC/SDHCI as boot-relevant hardware. Wireless, graphics, Bluetooth, audio and netfilter drivers are available as modules where that keeps the kernel smaller. This is consistent with the Linux firmware model: a driver requests a named firmware object and the kernel searches the configured firmware locations before returning success or failure to the driver. The relevant upstream description is https://docs.kernel.org/6.14/driver-api/firmware/introduction.html and the request API is documented at https://www.kernel.org/doc./html/next/driver-api/firmware/request_firmware.html.

Firmware is therefore an image input, not a source-tree asset. scripts/stage-firmware.sh takes a locally supplied tree from CORE7_FIRMWARE_SOURCE, or from /lib/firmware or /usr/lib/firmware, and copies the families used by the selected kernel drivers. The staging set covers Intel wireless and Bluetooth, Realtek NIC and wireless devices, Atheros, MediaTek, Broadcom, AMD GPU, Intel GPU and the signed wireless regulatory database. The image target depends on this staging step. If the source is absent, the build stops instead of creating an image whose driver support is only nominal. The resulting tree is copied to /lib/firmware by scripts/mkrootfs-image.sh and is not committed because vendor firmware has separate licensing and distribution terms.

The normal build check is:
.CODE "make check"
It exercises the cross-toolchain, the compatibility layer, CPM, the native Core7 utilities, the available ports, shell syntax, the kernel profile and the QEMU availability check. A complete persistent root image is produced with:
.CODE "make rootfs-image"
Boot media and a target update bundle are produced with:
.CODE "CORE7_FIRMWARE_SOURCE=/path/to/licensed/firmware make iso"
.CODE "make disk-image"
.CODE "make update-bundle"
The QEMU smoke path is:
.CODE "QEMU_DISK=build/core7-uefi.img \\"
.CODE "QEMU_BIOS=/path/to/OVMF_CODE.fd scripts/run-qemu.sh"

Wireless operation follows the Linux nl80211 model. wpa_supplicant is the user-space WPA and IEEE 802.1X component; it asks the kernel driver to scan and associate, performs the WPA/RSN handshake and keeps the connection state. This separation is the reason the Core7 image includes both a driver family and the userspace combination of iw, wpa_supplicant, wpa_cli and wpa_passphrase. The upstream project describes this design and its supported driver interface at https://www.w1.fi/wpa_supplicant/ and its developer documentation at https://www.w1.fi/wpa_supplicant/devel/.

The Core7 front-end stores network configuration in /etc/wpa_supplicant.conf and exposes the small set of actions needed on an installed system:
.CODE "core7wifi list"
.CODE "core7wifi scan"
.CODE "core7wifi status"
.CODE "core7wifi connect SSID PASSPHRASE"
.CODE "core7wifi restart"
.CODE "core7wifi disconnect"
At boot, /etc/rc detects wireless interfaces, brings them up, starts the supplicant, waits for an association and starts DHCP. CORE7_WIFI=0 disables that worker, CORE7_NETWORK=0 disables DHCP workers, and CORE7_NTP_SERVER changes the SNTP host. The restart path uses the Toybox-compatible killall command; it does not rely on pkill.

The ping change is intentionally a kernel policy change rather than a setuid workaround. Linux documents net.ipv4.ping_group_range as the inclusive group-ID range allowed to create ICMP datagram sockets; the default range can deny even root. Core7 writes 0 99999999 during boot so normal console users can use ping and ping6. The definition and security implications are in the kernel IP sysctl documentation at https://docs.kernel.org/networking/ip-sysctl.html.

The base image starts with a locked root password. This avoids shipping a known credential. During installation or first boot, the account utility can set the root password and create a normal operator account:
.CODE "core7user passwd root"
.CODE "core7user add operator"
.CODE "core7user passwd operator"
.CODE "core7user list"
Toybox supplies getty, login, passwd, useradd, userdel, groupadd, su and chroot. Toybox is a multicall binary selected by the name of the installed symlink, which is also how the Core7 image exposes the commands. Its upstream build and installation model is described at https://landley.net/toybox/quick.html.

Dropbear supplies the SSH server and client path. /etc/rc creates an Ed25519 host key when one is not present and starts the daemon unless CORE7_SSH=0 is set. Authentication uses the installed account database; it is not a separate emergency login mechanism. The version source and current release material are maintained at https://dropbear.nl/mirror/dropbear.html.

TLS is provided by OpenSSL and is used by curl and by the HTTPS-capable package/update paths. The CA bundle is installed at /etc/ssl/certs/ca-certificates.crt. curl's normal HTTPS behaviour is to validate the peer certificate against a local CA store and reject the transfer when the chain or hostname does not validate. Core7 does not turn off that verification as a workaround. The relevant curl documentation is https://curl.se/docs/sslcerts.html and https://everything.curl.dev/usingcurl/tls/verify.html; the OpenSSL reference is https://docs.openssl.org/.

CPM reads the first repository URL from /etc/cpm/repositories. cpm update fetches the repository index and cpm install package-name resolves a named package through that index. The configured repository is HTTPS. Transport security is in place, but repository metadata signing and key rotation are separate release controls and should be added before treating an untrusted public package service as a production trust root.

nftables is loaded from /etc/nftables.conf during /etc/rc. The kernel side uses the netfilter tables and connection-tracking modules while the user side supplies nft and its libmnl/libnftnl dependencies. CORE7_FIREWALL=0 skips the boot-time load for controlled diagnostics. The syntax and ruleset model should be checked against the Netfilter documentation at https://wiki.nftables.org/wiki-nftables/index.php/Main_Page.

Kernel replacement is done without rebuilding the host installation environment. make update-bundle creates a tar archive containing vmlinuz, initramfs.img.gz and the matching lib/modules release tree. On a running target, core7-update accepts a local bundle, an HTTPS bundle URL, or a kernel plus a separate initramfs:
.CODE "core7-update /path/to/core7-update.tar.gz"
.CODE "core7-update https://example.org/releases/core7-update.tar.gz"
.CODE "core7-update /path/to/vmlinuz /path/to/initramfs.img.gz"
The updater installs modules, runs depmod when available, locates a vfat EFI partition containing both grub.cfg and EFI/BOOT, backs up the current kernel and initramfs, writes the new payload and refreshes /boot/vmlinuz. It refuses an ambiguous partition rather than selecting a disk by guesswork.

The generated root image is intended to be inspected as an ordinary ext4 filesystem. It should contain /lib/firmware with the locally staged driver files, /etc/ssl/certs/ca-certificates.crt, /etc/cpm/repositories, /etc/nftables.conf, /etc/wpa_supplicant.conf, the Core7 network front-end and the target update tool. The repository state used for this reference passed make check and make rootfs-image. That proves the build and image assembly path; it does not claim that every wireless, graphics or audio chipset has been tested on physical hardware.

For a target release, build the image and kernel from one revision, record the output checksum, boot the media in the target's UEFI mode and, when required, its legacy BIOS mode, then check keyboard input, root detection, display output, storage read/write, Wi-Fi association, DHCP and DNS, SSH login, HTTPS certificate validation, firewall loading, SNTP, audio and reboot. Keep a known-good kernel and update bundle available before changing the installed ESP.

The implementation decisions in this document were checked against the Linux kernel firmware and IP sysctl documentation, the wpa_supplicant project documentation, the curl TLS and CA documentation, the OpenSSL documentation, the Netfilter nftables HOWTO, the Dropbear project page and the Toybox quick-start documentation. These references are deliberately named here so that the repository description can be compared with upstream behaviour instead of relying on invented terminology or generic claims.

.FOOT
