." Core7 Platform Reference Guide
." Render with: groff -ms -t -Tpdf CORE7_Platform_Reference_Guide.ms > CORE7_Platform_Reference_Guide.pdf
.nr PS 10
.nr VS 13
.nr PD 0.55v
.nr PO 0.72i
.nr LL 7.05i
.nr LT 7.05i
.nh
.ad l
.ds REVISION 2026-12-07
.ds BLUE black
.PH "'Core7 Platform Reference''Engineering Documentation'"
.PF "'Core7 Platform Reference''Revision \*[REVISION]''Page %'"
.de H1
.sp 1.0v
.ne 4
.ft B
.ps 16
.vs 19
\m[\\*[BLUE]]\\$1\m[]
.ft R
.ps 10
.vs 13
.sp .3v
..
.de H2
.sp .65v
.ne 3
.ft B
.ps 11
.vs 13
\m[\\*[BLUE]]\\$1\m[]
.ft R
.ps 10
.vs 13
.sp .15v
..
.de CODE
.sp .18v
.in .18i
.ft B
.ps 9
.vs 11
\\$1
.br
.ft R
.ps 10
.vs 13
.in 0
.sp .18v
..
.de NOTE
.sp .35v
.in .18i
.ft B
\m[\\*[BLUE]]\\$1\m[]
.ft R
.in 0
.sp .35v
..
.de BODY
.sp .22v
..

.sp 3.7i
.ce 1
.ps 30
.ft B
\m[\\*[BLUE]]CORE7\m[]
.ft R
.ps 10
.sp .45v
.ce 2
.ps 18
Platform Reference
Engineering Documentation
.ps 10
.sp 1.0v
.ce 5
x86_64 Linux + musl
Linux 6.6.21  |  musl 1.2.5  |  UEFI/GPT
Build and runtime reference
Revision \*[REVISION]
.bp

.H1 "Document scope"
This document describes the interfaces that make up the Core7 platform: the image build, the boot path, the target filesystem, the network and security services, and the update procedure. It is written against the repository state at revision \*[REVISION]. A command shown here is either a repository Make target, a file installed into the target image, or an operational command exposed by the target runtime.

Core7 is assembled from a Clang/LLD cross-toolchain, musl, selected OpenBSD utilities, Toybox, a small native package manager and the Keel init process. The target image contains an initramfs, a persistent ext4 root filesystem labelled CORE7_SYS, an EFI payload and a minimal set of runtime services. The design keeps the boot path inspectable: storage discovery and early mounts are handled by Keel, while /etc/rc starts the ordinary target services.

.H2 "Platform at a glance"
.TS
nowarn box tab(|) ;
lw(1.0i) | lw(2.1i) | lw(2.2i).
Layer | Repository implementation | Target contract
_
Boot | Linux 6.6.21, Keel, initramfs | /init -> /sbin/keel
Root filesystem | ext4 image, label CORE7_SYS | /etc, /bin, /sbin, /lib
Network | iw, wpa_supplicant, DHCP, SNTP | /etc/wpa_supplicant.conf
Security | accounts, Dropbear, OpenSSL, nftables | /etc/shadow, /etc/ssl, /etc/nftables.conf
Updates | kernel bundle and core7-update | EFI payload plus /boot/vmlinuz
.TE

.H1 "System and boot model"
The kernel starts /init, a symlink to /sbin/keel. Keel mounts proc, sysfs, devtmpfs, devpts and the runtime filesystems, loads storage and input support when needed, locates the CORE7_SYS filesystem and pivots into it. The target's /etc/rc then applies the network, firewall, account, SSH, wireless and time configuration before Keel starts getty on the available consoles.

.CODE "Firmware or UEFI/BIOS"
.CODE "        |"
.CODE "        v"
.CODE "Linux 6.6.21 -> /init -> /sbin/keel"
.CODE "        |"
.CODE "        +-- early mounts and storage discovery"
.CODE "        +-- persistent root: LABEL=CORE7_SYS"
.CODE "        +-- /etc/rc: network, firewall, SSH, Wi-Fi, NTP"
.CODE "        +-- getty/login on console and serial line"

.ne 20
.sp .2v
\X'pdf: pdfpic docs/assets/core7-boot-path.pdf -C 6.15i 3.60i'
.sp 3.60i
.sp .1v
.ce 1
\fI Figure 2. Core7 boot path from firmware to the supervised target console. Source: src/keel/keel.c, scripts/core7-grub.cfg and rootfs/etc/rc. \fR
.sp .35v
The initramfs is deliberately limited to the work needed before the persistent root is available. Keel mounts the runtime filesystems, loads the storage and HID module set, validates the ext4 superblock label and pivots to CORE7_SYS. Only after that boundary does the target policy script start the ordinary services.

The boot boundary follows the Linux initramfs model described at https://docs.kernel.org/filesystems/ramfs-rootfs-initramfs.html and https://docs.kernel.org/admin-guide/initrd.html. The UEFI firmware hand-off is specified by the UEFI Forum at https://uefi.org/specs/UEFI/2.10/03_Boot_Manager.html.

The kernel profile builds NVMe, SATA/AHCI, SCSI disk, USB storage/UAS, VirtIO block, xHCI, USB HID and MMC/SDHCI as boot-relevant support. Wireless, graphics, Bluetooth, audio and netfilter drivers remain modular where practical. This split keeps storage and input available before the root pivot without forcing every hardware family into the base kernel.

Linux drivers request firmware by name and receive either the requested object or an error. Core7 therefore treats firmware as an image input rather than a source-tree asset. scripts/stage-firmware.sh reads CORE7_FIRMWARE_SOURCE, /lib/firmware or /usr/lib/firmware, stages Intel wireless and Bluetooth, Realtek, Atheros, MediaTek, Broadcom, AMD GPU, Intel GPU and the wireless regulatory database, and stops if no source is available. scripts/mkrootfs-image.sh copies the staged tree to /lib/firmware. The firmware itself is not committed because vendor firmware has independent licensing and redistribution terms.

The firmware API and lookup behaviour are described by the Linux kernel documentation at https://docs.kernel.org/6.14/driver-api/firmware/introduction.html and https://www.kernel.org/doc./html/next/driver-api/firmware/request_firmware.html.

.ne 18
.sp .2v
\X'pdf: pdfpic docs/assets/core7-firmware-lifecycle.pdf -C 6.15i 3.23i'
.sp 3.23i
.sp .1v
.ce 1
\fI Figure 3. Firmware lifecycle from a licensed host tree to a driver-visible runtime object. Source: scripts/stage-firmware.sh and scripts/mkrootfs-image.sh. \fR
.sp .35v
The important failure mode is intentional: a kernel module can be present while the hardware remains unusable if its named firmware object is absent. Staging therefore happens before image creation, and the image build stops when the input tree cannot be found. The signed regulatory database is treated as part of the wireless runtime contract, not as an optional decoration.

.H1 "Build contract"
The build is intentionally driven from the repository root. The fastest complete validation is:
.CODE "make check"
This covers the cross-toolchain, compatibility layer, CPM, native Core7 utilities, available port tests, shell syntax, kernel profile validation and the QEMU availability check. The persistent root image is built with:
.CODE "make rootfs-image"
The image target installs the shell, account tools, networking stack, TLS and CA files, SSH, firewall, audio utilities, desktop runtime, kernel modules and staged firmware before creating build/core7-rootfs.ext4.

Boot media and the update bundle are separate outputs:
.CODE "CORE7_FIRMWARE_SOURCE=/path/to/licensed/firmware make iso"
.CODE "make disk-image"
.CODE "make update-bundle"
The standard QEMU invocation is:
.CODE "QEMU_DISK=build/core7-uefi.img \\"
.CODE "QEMU_BIOS=/path/to/OVMF_CODE.fd scripts/run-qemu.sh"

.ne 20
.sp .2v
\X'pdf: pdfpic docs/assets/core7-build-pipeline.pdf -C 6.15i 3.36i'
.sp 3.36i
.sp .1v
.ce 1
\fI Figure 4. Core7 build pipeline and artifact boundaries. Source: Makefile, scripts/mkinitramfs.sh, scripts/build-esp-image.sh and scripts/build-disk-image.sh. \fR
.sp .35v
The pipeline separates a persistent root image from the initramfs and from the EFI/disk wrappers. This matters operationally: a rootfs change does not imply that the ESP has been refreshed, and a kernel update bundle is not the same object as an installable disk image.

.TS
nowarn box tab(|) ;
lw(1.5i) | lw(1.3i) | lw(2.5i).
Output | Producer | Purpose
_
build/core7-rootfs.ext4 | make rootfs-image | Installed persistent root
build/initramfs.img.gz | make initramfs | Early boot filesystem
build/core7-update.tar.gz | make update-bundle | Kernel, initramfs and modules
build/core7-uefi.img | make disk-image | UEFI/GPT test or install image
.TE

Firmware is deliberately validated before image creation. A clean build host must provide a licensed firmware directory through CORE7_FIRMWARE_SOURCE. The resulting image should contain /lib/firmware, /etc/ssl/certs/ca-certificates.crt, /etc/cpm/repositories, /etc/nftables.conf, /etc/wpa_supplicant.conf, /sbin/core7wifi and /sbin/core7-update.

.H1 "Network and wireless"
wpa_supplicant is the user-space WPA and IEEE 802.1X component. It asks the Linux wireless driver to scan and associate, performs the WPA/RSN handshake and keeps the connection state. Core7 includes the nl80211 path through iw, wpa_supplicant, wpa_cli and wpa_passphrase. The upstream project documentation is at https://www.w1.fi/wpa_supplicant/ and the developer documentation is at https://www.w1.fi/wpa_supplicant/devel/.

.H2 "wpa_supplicant component model"
The upstream architecture is reproduced below as a technical reference figure. It shows the control interface used by wpa_cli and graphical front ends, the event loop, the driver interface, the WPA/WPA2 and EAPOL state machines, the EAP methods and the kernel wireless driver boundary. In Core7, this model maps to the nl80211 path used by iw and the wpa_supplicant service started from /etc/rc.

.sp .2v
\X'pdf: pdfpic docs/assets/wpa-supplicant-architecture.pdf -C 6.15i 4.08i'
.sp 4.08i
.sp .1v
.ce 1
\fI Figure 1. wpa_supplicant architecture and driver boundary. Source: https://www.w1.fi/wpa_supplicant/devel/ \fR
.sp .35v
The figure is included to make the integration boundary explicit: Core7 does not implement WPA state machines itself; it configures and supervises the upstream supplicant, while the kernel supplies the device driver and nl80211 interface.

The installed front-end stores network configuration in /etc/wpa_supplicant.conf:
.CODE "core7wifi list"
.CODE "core7wifi scan"
.CODE "core7wifi status"
.CODE "core7wifi connect SSID PASSPHRASE"
.CODE "core7wifi restart"
.CODE "core7wifi disconnect"
During boot, /etc/rc detects wireless interfaces, brings them up, starts the supplicant, waits for association and starts DHCP. CORE7_WIFI=0 disables wireless startup. CORE7_NETWORK=0 disables DHCP workers. CORE7_NTP_SERVER selects the SNTP server, with pool.ntp.org as the default. The restart path uses Toybox killall and does not depend on pkill.

The ping change uses the kernel's ICMP datagram policy instead of a setuid executable. Linux defines net.ipv4.ping_group_range as the inclusive group-ID range permitted to create ping sockets. Core7 writes 0 99999999 during boot so normal console users can use ping and ping6. The upstream definition is in https://docs.kernel.org/networking/ip-sysctl.html.

.TS
nowarn box tab(|) ;
lw(1.45i) | lw(1.15i) | lw(2.5i).
Variable | Default | Effect
_
CORE7_WIFI | 1 | Start wpa_supplicant for detected wireless interfaces
CORE7_NETWORK | 1 | Start DHCP workers for non-loopback interfaces
CORE7_NTP_SERVER | pool.ntp.org | Set the SNTP server
CORE7_FIREWALL | 1 | Load /etc/nftables.conf during boot
CORE7_SSH | 1 | Start Dropbear during boot
.TE

.H1 "Accounts, TLS and firewall"
The shipped root entry is locked so the image does not contain a known credential. The installer or first boot sets the root password. core7user edits the target account files and uses SHA-512 crypt:
.CODE "core7user passwd root"
.CODE "core7user add operator"
.CODE "core7user passwd operator"
.CODE "core7user list"
Toybox provides getty, login, passwd, useradd, userdel, groupadd, su and chroot. The Toybox project documents its multicall installation and cross-build model at https://landley.net/toybox/quick.html.

Dropbear starts from /etc/rc, creates an Ed25519 host key when necessary and authenticates against the normal account database. CORE7_SSH=0 disables automatic startup. The project source and release material are maintained at https://dropbear.nl/mirror/dropbear.html.

OpenSSL provides the TLS implementation used by curl and the HTTPS-capable package and update paths. The CA bundle is installed at /etc/ssl/certs/ca-certificates.crt. curl validates the peer certificate against its CA store and rejects a transfer when the certificate chain or hostname does not validate. Core7 does not use --insecure as a normal operating mode. Reference documentation is available at https://docs.openssl.org/, https://curl.se/docs/sslcerts.html and https://everything.curl.dev/usingcurl/tls/verify.html.

CPM reads the first repository URL from /etc/cpm/repositories:
.CODE "cpm update"
.CODE "cpm install package-name"
The repository transport is HTTPS. Transport protection and package authenticity are separate controls; repository metadata signing and key rotation remain release-hardening work.

nftables is loaded from /etc/nftables.conf during /etc/rc. The kernel side uses netfilter tables and connection tracking, while the user side supplies nft and its libmnl/libnftnl dependencies. CORE7_FIREWALL=0 skips the boot-time load for controlled diagnostics. The syntax and ruleset model are documented at https://wiki.nftables.org/wiki-nftables/index.php/Main_Page.

.ne 20
.sp .2v
\X'pdf: pdfpic docs/assets/core7-runtime-control-plane.pdf -C 6.15i 3.49i'
.sp 3.49i
.sp .1v
.ce 1
\fI Figure 5. Core7 runtime control plane: network, security and kernel policy branches launched by /etc/rc. Source: rootfs/etc/rc and the corresponding rootfs configuration files. \fR
.sp .35v
The control plane is intentionally small. Each branch has an explicit enable switch and a visible configuration file: Wi-Fi and DHCP are separate from time synchronization, Dropbear uses the normal account database, nftables consumes a checked-in ruleset, and ping permission is set through the kernel sysctl rather than a privileged executable.

.H1 "Kernel and ESP updates"
make update-bundle creates a tar archive containing vmlinuz, initramfs.img.gz and the matching lib/modules release tree. On a running target, core7-update accepts a local bundle, an HTTPS bundle URL, or a kernel plus a separate initramfs:
.CODE "core7-update /path/to/core7-update.tar.gz"
.CODE "core7-update https://example.org/releases/core7-update.tar.gz"
.CODE "core7-update /path/to/vmlinuz /path/to/initramfs.img.gz"
The updater installs modules, runs depmod when available, locates a vfat EFI partition containing both grub.cfg and EFI/BOOT, backs up the current kernel and initramfs, writes the new payload and refreshes /boot/vmlinuz. It refuses an ambiguous partition rather than selecting a disk by guesswork.

.TS
nowarn box tab(|) ;
lw(1.55i) | lw(3.3i).
Operation | Target-side result
_
Bundle input | vmlinuz, initramfs.img.gz and lib/modules/<release>
Module install | /lib/modules/<release> plus depmod when available
ESP selection | vfat partition with grub.cfg and EFI/BOOT
Rollback preparation | Existing ESP kernel and initramfs copied to .bak files
Live system copy | New kernel also written to /boot/vmlinuz
.TE

Keep a known-good kernel and update bundle before changing the installed ESP. The updater is intentionally conservative about disk selection.

.ne 20
.sp .2v
\X'pdf: pdfpic docs/assets/core7-update-lifecycle.pdf -C 6.15i 3.36i'
.sp 3.36i
.sp .1v
.ce 1
\fI Figure 6. Kernel and ESP update lifecycle. Source: rootfs/sbin/core7-update and Makefile target update-bundle. \fR
.sp .35v
The update tool accepts either a local artifact or a remote URL, but the write path is the same: unpack to a temporary directory, install matching modules, identify the Core7 ESP by its vfat content, retain backups, write the new payload and synchronize the live kernel copy. It does not choose a disk merely because it is the first block device returned by a glob.

.H1 "Verification and release"
The repository verification completed with make check. The complete image path completed with make rootfs-image and produced build/core7-rootfs.ext4. Those checks establish that the source, target ports, kernel profile and image assembly work together. They do not claim physical support for every possible wireless, graphics or audio chipset.

.TS
nowarn box tab(|) ;
lw(1.45i) | lw(3.5i).
Test | What it proves
_
make check | Toolchain, ports, scripts, utilities, kernel profile and QEMU availability
make rootfs-image | Root filesystem assembly, ownership and firmware injection
Image inspection | Firmware tree, CA bundle, CPM, firewall and network tools are present
QEMU boot | Kernel, initramfs, Keel and root pivot are usable in the emulated path
Physical boot | Actual UEFI/BIOS, storage, display, wireless, audio and resume behaviour
.TE

Before a physical release, build the final kernel and image from one revision, record the checksum, boot spare media in UEFI and, where required, legacy BIOS mode, then verify keyboard input, root detection, display output, storage read/write, Wi-Fi association, DHCP and DNS, SSH login, HTTPS certificate validation, firewall loading, SNTP, audio and reboot. Keep the previous kernel and a rollback bundle available.

.ne 18
.sp .2v
\X'pdf: pdfpic docs/assets/core7-release-verification.pdf -C 6.15i 3.35i'
.sp 3.35i
.sp .1v
.ce 1
\fI Figure 7. Release verification ladder from repository checks to physical hardware evidence. Source: Makefile target check and the release procedure in this guide. \fR
.sp .35v
No single green check proves hardware coverage. `make check` validates source and build contracts; image inspection validates installation contents; QEMU validates the emulated boot path; physical testing is still required for the machine-specific firmware, display, storage, wireless, audio and resume behaviours.

.H1 "Upstream references"
The Linux firmware API and firmware lookup model are documented at https://docs.kernel.org/6.14/driver-api/firmware/introduction.html. Initramfs and early userspace are described at https://docs.kernel.org/filesystems/ramfs-rootfs-initramfs.html and https://docs.kernel.org/admin-guide/initrd.html. The UEFI boot manager model is specified at https://uefi.org/specs/UEFI/2.10/03_Boot_Manager.html. Kernel module build and installation conventions are documented at https://docs.kernel.org/kbuild/modules.html. The Linux IP sysctl reference, including ping_group_range, is at https://docs.kernel.org/networking/ip-sysctl.html. The wireless client and nl80211 model are documented by wpa_supplicant at https://www.w1.fi/wpa_supplicant/ and https://www.w1.fi/wpa_supplicant/devel/. TLS and CA verification behaviour is documented by OpenSSL at https://docs.openssl.org/ and curl at https://curl.se/docs/sslcerts.html. Netfilter's nftables reference is at https://wiki.nftables.org/wiki-nftables/index.php/Main_Page. Dropbear is maintained at https://dropbear.nl/mirror/dropbear.html and Toybox's build and installation model is described at https://landley.net/toybox/quick.html.

The repository files remain the source of truth for Core7-specific behaviour: Makefile, kernel/configs, scripts/stage-firmware.sh, scripts/mkrootfs-image.sh, rootfs/etc/rc, rootfs/etc/nftables.conf, rootfs/etc/wpa_supplicant.conf, rootfs/sbin/core7wifi and rootfs/sbin/core7-update.
