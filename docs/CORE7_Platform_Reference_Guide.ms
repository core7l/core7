." Core7 Platform Reference Manual
." Render with:
." groff -ms -t -Tpdf docs/CORE7_Platform_Reference_Guide.ms > CORE7_Platform_Reference_Guide.pdf
.nr PS 10
.nr VS 13
.nr PD 0.55v
.nr PO 0.72i
.nr LL 7.05i
.nr LT 7.05i
.nh
.ad l
.ds REVISION 2026-12-07
.PH "'Core7 Platform Reference''Engineering Manual'"
.PF "'Core7 Platform Reference''Revision \*[REVISION]''Page %'"

.de H1
.sp 1.1v
.br
.ft B
.ps 15
.vs 18
.nr an-no 0
.nr an-depth 1
.tp 2
.ne 3
.ti 0
\$1
.ft R
.ps 10
.vs 13
..
.de H2
.sp 0.75v
.br
.ft B
.ps 11
.vs 14
.ne 2
.ti 0
\$1
.ft R
.ps 10
.vs 13
..
.de H3
.sp 0.35v
.br
.ft B
.ps 10
.vs 13
.ne 2
.ti 0
\$1
.ft R
..
.de CODE
.sp 0.25v
.ft CR
.ps 8.5
.vs 10
.nf
\$1
.fi
.ft R
.ps 10
.vs 13
.sp 0.25v
..
.de NOTE
.sp 0.3v
.ft B
Note:
.ft R
\$1
.sp 0.3v
..
.de TERM
.br
.ti 0
.ft B
\$1
.ft R
..

.ce 5
.sp 2.2i
.ft B
.ps 28
.vs 32
CORE7
.ps 17
.vs 21
Platform Reference Manual
.ft R
.ps 11
.vs 14
x86_64 Linux system for UEFI/GPT hardware
.ps 10
.vs 13
Linux 6.6.21  |  musl 1.2.5  |  Keel init
.sp 0.35i
Repository documentation
.sp 0.15i
Revision \*[REVISION]
.ps 10
.vs 13
.bp

.H1 "Contents"
.sp 0.2v
.TS
box tab(|) allbox;
l l l.
Part|Chapter|Subject
_
I|1|Introduction
I|2|Building and installing
I|3|Boot process
II|4|System administration
II|5|Network configuration
II|6|Security and trust
II|7|Updating the installed system
III|8|Kernel and release engineering
Appendix|A|Repository source map
Appendix|B|External references and licenses
Appendix|C|Glossary
.TE
.sp 0.45v
This table is the reading order for the manual. The repository is the
authoritative source for implementation details; this document explains
how those details fit together and how to operate the resulting image.

.H1 "Preface"
.H2 "Intended audience"
This manual is for engineers building, installing, operating, or reviewing
the Core7 platform. It assumes familiarity with a shell, a Linux system,
UEFI boot, and basic TCP/IP administration. It is also intended to be
useful during a release review: commands are shown where a procedure must
be repeatable, while source paths identify the implementation that should
be inspected when a behaviour changes.

.H2 "Organization of this manual"
Part I describes the image and its path from firmware to a login prompt.
Part II covers the facilities used on an installed machine: accounts,
storage, networking, time, TLS, firewalling, and remote administration.
Part III records the kernel and release workflow. The appendices provide a
source map, licensing and external references, and a short glossary.

Each chapter begins with a Synopsis. The Synopsis states what the chapter
covers; the sections that follow provide the operational detail. This
organization follows the chapter-oriented style of the FreeBSD Handbook,
which is used here as the editorial reference for a technical system
manual.

.H2 "Conventions used in this manual"
.TS
box tab(|) allbox;
l l.
Notation|Meaning
_
\f[CR]command\f[R]|A command entered in a shell
\f[CR]/absolute/path\f[R]|A path in the target filesystem
\f[I]reference\f[R]|A linked external document or figure
Note:|A condition that can change the result of a procedure
.TE

.NOTE "Commands that write a disk or replace an installed system are
marked clearly. Confirm the target device before using them."

.H1 "Part I — System overview"
.H1 "1. Introduction"
.H2 "1.1. Synopsis"
Core7 is a small x86_64 Linux distribution assembled as a bootable UEFI
image. The system uses a Linux kernel, a musl userland, Keel as the early
userspace init, OpenBSD-derived utilities, Toybox support utilities, and a
small set of Core7 administration programs. The design favours a short,
inspectable boot path and a root filesystem that can be reproduced from
the repository.

.H2 "1.2. Platform identity"
.TS
box tab(|) allbox;
l l.
Property|Value
_
Architecture|x86_64
Firmware path|UEFI with a GPT disk
Kernel|Linux 6.6.21
C library|musl 1.2.5
Init|Keel, PID 1
Runtime filesystem|ext4, label CORE7_SYS
Boot files|EFI/BOOT/BOOTX64.EFI, vmlinuz, core7.initrd
Network control|dhclient, wpa_supplicant, core7wifi
Package/update control|CPM and core7-update
.TE

The values above describe the platform profile in this repository. A
machine-specific driver, firmware package, or kernel configuration can
still affect the hardware that is usable after boot.

.H2 "1.3. Repository model"
.TS
box tab(|) allbox;
l l.
Path|Responsibility
_
\f[CR]Makefile\f[R]|Build graph for kernel, rootfs, images, checks, and bundles
\f[CR]kernel/configs/x86_64-hardware.config\f[R]|Hardware-oriented kernel profile
\f[CR]src/keel/keel.c\f[R]|PID 1, early mounts, module loading, pivot, and getty
\f[CR]rootfs/etc/rc\f[R]|Installed-system startup and service sequencing
\f[CR]rootfs/sbin/core7wifi\f[R]|Wi-Fi scan, status, and association frontend
\f[CR]rootfs/sbin/core7-update\f[R]|Kernel, initramfs, and ESP update procedure
\f[CR]scripts/stage-firmware.sh\f[R]|Stages separately supplied firmware
\f[CR]docs/\f[R]|Human-readable platform and release documentation
.TE

.H2 "1.4. What this manual does not claim"
The build configuration enables support for the devices represented by its
kernel profiles, but no source tree can prove that every laptop, adapter,
firmware revision, or storage controller has been tested. Hardware
acceptance remains a release activity. Record the machine model, kernel
log, firmware source, and network result when adding a platform to the
supported-hardware list.

.H1 "2. Building and installing"
.H2 "2.1. Synopsis"
The normal build starts on a Linux host with the toolchain and kernel-build
dependencies installed. It produces a root filesystem, a kernel and
initramfs, a UEFI boot layout, and optionally an ISO, disk image, or update
bundle. The image build is deterministic only with respect to the inputs
that are pinned or recorded by the repository; firmware remains an
external input because its redistribution terms vary by vendor.

.H2 "2.2. Host requirements"
The kernel build requires the standard compiler and build tools together
with the tools listed by the kernel build documentation: GCC or a
compatible compiler, GNU make, flex, bison, bc, Perl, OpenSSL development
headers, libelf development headers, and the utilities required by the
selected filesystem and image targets. Verify the host before starting a
release build.

.CODE "make check"

The check target is the repository entry point for static and structural
validation. Build the individual artifacts explicitly when diagnosing a
failure.

.CODE "make rootfs-image
CORE7_FIRMWARE_SOURCE=/path/to/licensed/firmware make iso
make disk-image
make update-bundle"

.H3 "2.2.1. Reproducible build record"
Before a release build, record the Git revision, host distribution,
compiler version, kernel configuration source, firmware directory
identity, and exact make target. A short manifest beside the image is
enough, provided it can be matched to the checksum and source revision.
Run a clean build when comparing releases. If cached objects are used,
record that fact because compiler, firmware, generated configuration, and
file ordering can all change the image.

.CODE "git rev-parse HEAD
make check
sha256sum core7.iso"

.H2 "2.3. Build artifacts"
.TS
box tab(|) allbox;
l l.
Artifact|Purpose
_
\f[CR]rootfs.img\f[R]|ext4 root filesystem labelled CORE7_SYS
\f[CR]vmlinuz\f[R]|Linux kernel loaded by the UEFI path
\f[CR]core7.initrd\f[R]|Keel-based early userspace image
\f[CR]core7.iso\f[R]|Bootable ISO for installation or test
\f[CR]core7-disk.img\f[R]|GPT disk image with ESP and root partition
\f[CR]core7-update-*.tar\f[R]|Target-side update bundle
.TE

.H2 "2.4. Firmware input"
Firmware is staged only when a source directory is supplied to the build.
The source must be obtained under terms that permit the intended use. The
resulting image should record the firmware package or source revision in
the release manifest. An empty \f[CR]rootfs/lib/firmware\f[R] is a valid
build result, but it is not a valid hardware-support claim for devices
whose drivers require firmware.

.H2 "2.5. Installation"
Boot the ISO or disk image in a test environment first. The installer
entry point is \f[CR]core7-installer\f[R]. It creates a GPT layout, formats
the ESP and the CORE7_SYS partition, installs the boot files, and writes
the image contents. The operation is destructive to the selected disk.

.CODE "core7-installer
ERASE-AND-INSTALL /dev/nvme0n1"

.NOTE "The device name is an example. Inspect the target with the host's
disk tools immediately before installation; never infer it from the
example."

.H2 "2.6. Virtual-machine smoke test"
The repository includes a QEMU path for a fast boot check. Use the exact
command documented by the current Makefile or release notes, because
machine, firmware, and disk-image options are part of the test result.
At minimum, verify that Keel reaches \f[CR]/etc/rc\f[R], the root filesystem
is mounted, a console appears, and the network tools can be invoked.

.bp
.H1 "3. Boot process"
.H2 "3.1. Synopsis"
Core7 follows a short UEFI-to-userspace path: firmware loads the EFI
loader, the loader starts the kernel and initramfs, Keel prepares the
initial mounts and drivers, and control moves to the installed root
filesystem. The following external figure is included as a reference
description of the Linux startup sequence; it is not a Core7-specific
trace.

.ne 25
.sp 0.2v
\X'pdf: pdfpic docs/assets/reference-linux-startup.pdf -C 3.28i 5.80i'
.sp 5.80i
.sp 0.1v
.ce 1
\fI Figure 1. Linux startup process. External reference by ScotXW, CC BY-SA 3.0; grayscale conversion used for this manual. Source: https://commons.wikimedia.org/wiki/File:Linux_startup_process_wip.svg \fR
.sp 0.35v

.H2 "3.2. UEFI and loader files"
The boot partition is the EFI System Partition. The fallback loader path
is \f[CR]EFI/BOOT/BOOTX64.EFI\f[R]. The loader configuration in
\f[CR]scripts/core7-grub-bootstrap.cfg\f[R] and
\f[CR]scripts/core7-grub.cfg\f[R] selects \f[CR]/vmlinuz\f[R] and
\f[CR]/core7.initrd\f[R]. The kernel command line identifies the root
filesystem by its CORE7_SYS label and provides the information Keel needs
to complete the transition to the installed system.

.H2 "3.3. Keel and the root transition"
Keel runs as PID 1 in the initramfs. Its early userspace responsibilities
include mounting proc, sysfs, devtmpfs, devpts, run, and tmp; creating
device nodes needed by the target; loading storage and input modules;
locating the ext4 filesystem labelled CORE7_SYS; and pivoting into the
installed root. Once the transition is complete, \f[CR]/etc/rc\f[R] starts
the installed runtime and a getty provides the console.

.H2 "3.4. Kernel profile"
The hardware profile is kept in
\f[CR]kernel/configs/x86_64-hardware.config\f[R]. Storage support includes
the MMC/eMMC/SDHCI family required by systems that expose internal cards
through those controllers. Wireless, graphics, audio, Bluetooth, USB,
NVMe, and common virtual-machine drivers are selected according to the
profile. Driver presence is not the same as firmware presence: inspect
\f[CR]/lib/firmware\f[R] and the kernel log when a device does not bind.

.H2 "3.5. Boot diagnostics"
Use the console and the kernel log as the first evidence source. A useful
triage record contains the exact image checksum, firmware mode, kernel
command line, storage label, and the last visible Keel message. If the
system reaches the root shell but networking is absent, continue with
Chapter 5 rather than treating boot success as network readiness.

.TS
box tab(|) allbox;
l l l.
Symptom|Likely boundary|First check
_
No EFI entry|Firmware or ESP|UEFI mode, ESP filesystem, loader path
Kernel stops early|Kernel or initramfs|Command line, initrd, Keel log
Root label not found|Storage or filesystem|Controller, ext4 label, device
Root mounted, no prompt|Runtime init|/etc/rc, getty, account files
Device absent|Driver or firmware|modprobe, dmesg, /lib/firmware
.TE

Keep the first failing boundary in the incident note. Reinstalling before
identifying that boundary destroys useful evidence and can turn a driver
or firmware problem into an apparently unrelated installation problem.

.H1 "Part II — Operations"
.H1 "4. System administration"
.H2 "4.1. Synopsis"
Core7 provides a small root-first console environment. Keel starts the
runtime, \f[CR]/etc/rc\f[R] applies sysctl and module settings, and getty
opens the local console. The first administrative task is to establish a
usable account and a password policy appropriate for the machine.

.H2 "4.2. Console and accounts"
The image contains the root account for installation and recovery. A
locked root password is intentional in the image produced for first boot;
it is not an indication that the machine has completed account setup.
Create an operator account and set credentials during provisioning.

.CODE "core7user add operator
passwd operator
passwd root"

The exact account helper and available options are defined by the
userland shipped in the image. Confirm the resulting entries in
\f[CR]/etc/passwd\f[R] and \f[CR]/etc/shadow\f[R], and verify that getty,
login, and the selected shell agree on the account policy.

.H2 "4.3. Filesystem layout"
.TS
box tab(|) allbox;
l l.
Path|Role
_
\f[CR]/boot\f[R]|Kernel, initramfs, and boot support files
\f[CR]/etc\f[R]|Runtime configuration, account databases, and startup scripts
\f[CR]/bin\f[R], \f[CR]/sbin\f[R]|User and administrative commands
\f[CR]/lib\f[R]|Shared libraries, modules, and firmware
\f[CR]/run\f[R]|Volatile runtime state
\f[CR]/tmp\f[R]|Temporary writable space
.TE

The installed root is identified by the filesystem label CORE7_SYS.
Persistent mounts should use stable labels or UUIDs rather than device
names that can change when disks are enumerated in a different order.

.H2 "4.4. Modules and firmware"
The runtime startup script loads modules required for storage, USB,
networking, input, and the selected graphics path. Firmware is separate
from the kernel module and must be staged under the directory expected by
the driver. For a failed device, compare the module list, firmware path,
and kernel log; installing a userspace command cannot repair a missing
firmware blob.

.H3 "4.4.1. First-boot review"
Treat the first boot as provisioning, not as a production state. Check the
clock, hostname, account state, mounted filesystems, firmware directory,
network interface names, and available storage before enabling remote
access. Save the output with the machine record.

.CODE "uname -a
mount
cat /etc/passwd
cat /etc/shadow
ip link
ls /lib/firmware"

Do not copy a populated shadow file or SSH host key from one machine to
another. Those files identify the installed machine and must be created
or rotated during provisioning.

.H1 "5. Network configuration"
.H2 "5.1. Synopsis"
Core7 separates the network driver from the network control plane. Wired
DHCP uses the installed DHCP client. Wi-Fi association uses
\f[CR]wpa_supplicant\f[R] through the \f[CR]core7wifi\f[R] frontend. Name
resolution, time synchronisation, TLS, and remote administration are
separate concerns and should be tested separately.

.H2 "5.2. Wired networking"
At startup, \f[CR]/etc/rc\f[R] brings up the configured interface and
requests a DHCP lease when the network profile enables it. The
\f[CR]CORE7_NETWORK\f[R] variable selects the interface or profile used by
the startup script. Confirm the lease, route, and resolver independently.

.CODE "ip link
ip addr
ip route
cat /etc/resolv.conf
ping -c 3 1.1.1.1"

.H2 "5.3. Wi-Fi control path"
\f[CR]wpa_supplicant\f[R] owns the association state machine. The frontend
only supplies control commands and configuration; it does not replace the
driver, nl80211, firmware, EAP methods, or TLS support inside the
supplicant. The official architecture figure is reproduced below in
grayscale as a technical reference.

.ne 18
.sp 0.2v
\X'pdf: pdfpic docs/assets/wpa-supplicant-architecture.pdf -C 6.15i 4.08i'
.sp 4.08i
.sp 0.1v
.ce 1
\fI Figure 2. wpa_supplicant architecture. Official project documentation; grayscale conversion used for this manual. Source: https://www.w1.fi/wpa_supplicant/devel/ \fR
.sp 0.35v

The Core7 frontend provides the following operational verbs:

.CODE "core7wifi list
core7wifi scan
core7wifi status
core7wifi connect SSID PASSWORD
core7wifi restart
core7wifi disconnect"

If scanning works but association fails, inspect firmware and driver
messages before changing the network configuration. If association works
but name resolution fails, inspect DHCP and resolver state. These are
different failure domains.

.H2 "5.4. Runtime network settings"
.TS
box tab(|) allbox;
l l.
Setting|Use
_
\f[CR]CORE7_NETWORK\f[R]|Selects the startup network interface/profile
\f[CR]CORE7_WIFI\f[R]|Enables the Wi-Fi startup path
\f[CR]WPA_CONFIG\f[R]|Selects the wpa_supplicant configuration
\f[CR]NTP_SERVER\f[R]|Selects the SNTP peer
\f[CR]PING_GROUP_RANGE\f[R]|Controls unprivileged ICMP socket access
.TE

The startup script applies the ping group range before ordinary network
use. If ping reports permission denied while the interface itself works,
check the sysctl value and the group permissions before changing the
network driver.

.H2 "5.5. Time synchronisation"
The \f[CR]sntp\f[R] applet is available through the installed command
links. An operator or a scheduled service must invoke it; the presence of
the applet alone does not create an automatic time policy. Time matters
for TLS certificate validation, logs, update verification, and incident
review.

.CODE "sntp -S pool.ntp.org
date"

.H3 "5.5.1. Network fault isolation"
.TS
box tab(|) allbox;
l l l.
Test|Pass result|Next boundary
_
ip link|Interface is present and UP|Driver and firmware
ip addr|Address or DHCP lease exists|DHCP and link
ip route|Default route exists|Routing
ping gateway|Local path works|Gateway and VLAN
ping address|Internet path works|DNS only if this passes
getent hosts host|Name resolves|Resolver configuration
curl https://host|TLS validates|Clock, CA bundle, client
.TE

Run these tests in order. A failed later test should not lead to changes
in an earlier layer that already passed. This ordering makes support
reports comparable between wired and wireless machines.

.H1 "6. Security and trust"
.H2 "6.1. Synopsis"
Security in Core7 is a chain of independent controls: account state,
filesystem permissions, firmware provenance, TLS validation, package
metadata, firewall policy, and remote-access configuration. A successful
boot or a successful DHCP lease is not evidence that the whole chain is
configured.

.H2 "6.2. Accounts and privilege"
Keep the root account locked for normal operation when an administrative
operator account is available. Use the smallest set of permissions needed
for provisioning and service maintenance. Review \f[CR]/etc/shadow\f[R]
after image creation and again after installation; credentials should
never be baked into a distributable image.

.H2 "6.3. HTTPS and certificate validation"
The HTTPS path depends on a TLS-capable client, a TLS library, and a
trusted CA bundle. \f[CR]curl\f[R] and the package/update path must use
certificate verification by default. A clock that is wrong can make a
valid certificate appear expired or not-yet-valid.

.ne 23
.sp 0.2v
\X'pdf: pdfpic docs/assets/reference-tls-handshake.pdf -C 5.35i 5.00i'
.sp 5.00i
.sp 0.1v
.ce 1
\fI Figure 3. Full TLS 1.2 handshake. External reference by Fleshgrinder, public domain; grayscale conversion used for this manual. Source: https://commons.wikimedia.org/wiki/File:Full_TLS_1.2_Handshake.svg \fR
.sp 0.35v

CPM remote repository support and package metadata signing are separate
release concerns. Do not describe an HTTP download as a secure package
channel merely because the payload is compressed. Record the repository
URL, certificate policy, package metadata, and verification result.

.H2 "6.4. Firewall policy"
The kernel provides the netfilter hooks used by firewall implementations.
The packet-flow reference below is included to anchor the vocabulary:
hooks, routing, filtering, and local delivery are distinct points in the
path. Core7 policy must be written and tested as configuration; enabling
the kernel hooks alone is not a firewall policy.

.ne 12
.sp 0.2v
\X'pdf: pdfpic docs/assets/reference-netfilter-packet-flow.pdf -C 6.15i 1.96i'
.sp 1.96i
.sp 0.1v
.ce 1
\fI Figure 4. Netfilter packet-flow reference. External reference by Jan Engelhardt, CC BY-SA 3.0; grayscale conversion used for this manual. Source: https://commons.wikimedia.org/wiki/File:Netfilter-packet-flow.svg \fR
.sp 0.35v

If nftables is installed, keep the ruleset in a reviewed file and load it
from the startup path only after the required interfaces exist. A firewall
test should cover established traffic, new inbound traffic, loopback,
DNS/NTP, SSH, and the failure behaviour when the ruleset cannot be loaded.

.H2 "6.5. Remote administration"
Dropbear is the supported small SSH server in the image when remote
administration is enabled. Generate host keys during installation or first
boot, restrict the listening interface, and use public-key authentication
where possible. Do not expose an SSH service before the account, firewall,
time, and logging policies have been checked.

.H3 "6.5.1. Security review before exposure"
Before connecting the machine to an untrusted network, verify that root
password login is disabled or restricted as intended, the operator
account has a unique credential, the host key is newly generated, the
firewall rules are loaded, and the clock is correct. Test one permitted
connection and one denied connection from a separate host. Record the
listening address and port; “SSH is installed” is not a security result.

.H1 "7. Updating the installed system"
.H2 "7.1. Synopsis"
The target-side update tool replaces the kernel and initramfs on the ESP
and updates the installed root payload according to the bundle manifest.
It does not invent a new kernel build on the target. A release engineer
builds and verifies the bundle on a host; the target applies that bundle
after checking its identity and contents.

.H2 "7.2. Bundle contents"
.TS
box tab(|) allbox;
l l.
Entry|Purpose
_
\f[CR]manifest\f[R]|Version, build identity, and expected files
\f[CR]vmlinuz\f[R]|Replacement kernel
\f[CR]core7.initrd\f[R]|Replacement early userspace image
\f[CR]rootfs payload\f[R]|Files changed in the installed root
\f[CR]checksums\f[R]|Integrity data for bundle entries
.TE

.H2 "7.3. Applying an update"
Inspect the manifest and the mounted ESP before applying a bundle. The
normal sequence is:

.CODE "core7-update verify /path/to/core7-update.tar
core7-update install /path/to/core7-update.tar
core7-update status"

The command names and options are defined by the installed
\f[CR]rootfs/sbin/core7-update\f[R]. Use its built-in help on the target
when the bundle format changes. Keep the previous kernel and initramfs
until the new boot has been observed successfully.

.H2 "7.4. Recovery and rollback"
The ESP should retain a known-good boot pair during an update window. If
the new kernel fails before the root transition, select the previous
loader entry or restore the previous pair from the release artifact. If
the root filesystem is inconsistent, boot a recovery environment and
restore from the verified image rather than editing a partially updated
system in place.

.H3 "7.4.1. Update transaction record"
For each update, record the old version, new version, bundle checksum,
target disk, ESP path, verification result, reboot time, and observed boot
result. An update is complete only after the machine has booted the new
pair and the operator has checked console, storage, network, and rollback.
If any check is missing, leave the machine marked pending.

.H1 "Part III — Release engineering"
.H1 "8. Kernel and release engineering"
.H2 "8.1. Synopsis"
Release work joins source revision, kernel configuration, rootfs contents,
firmware inputs, image layout, and test evidence. The output is not only
an image file: it is an image plus enough provenance to reproduce and
review the result.

.H2 "8.2. Kernel workflow"
The kernel source and configuration are kept in the repository. Use the
provided targets so that the selected profile, generated configuration,
module installation, and image assembly remain aligned.

.CODE "make kernel
make kernel-config
make kernel-profile"

When changing a kernel option, record the reason, the affected driver or
subsystem, and the test that demonstrates the change. In particular,
review storage, firmware loading, MMC/eMMC/SDHCI, Wi-Fi, graphics, USB,
and Bluetooth options together; a single missing dependency can look like
a userspace failure.

.H2 "8.3. Release verification"
.TS
box tab(|) allbox;
l l l.
Stage|Evidence|Minimum result
_
Source|Git revision and clean diff|Revision is recorded
Build|Host dependency and make output|All requested artifacts exist
Rootfs|Mount/list/label inspection|CORE7_SYS and expected tools present
Boot|UEFI or QEMU console|Keel reaches /etc/rc and getty
Storage|NVMe, USB, and MMC test where applicable|Expected device appears
Network|Wired DHCP and Wi-Fi association|Lease, route, and DNS verified
Security|TLS, accounts, firewall, SSH review|Policy matches release intent
Update|Bundle verify/install/reboot|New pair boots and rollback is known
.TE

.H2 "8.4. Release record"
Publish the image checksum, Git revision, kernel configuration, firmware
source and license, build host identity, test hardware, test commands,
known limitations, and rollback procedure. If a feature is compiled but
not tested, describe it as enabled rather than supported.

.H3 "8.4.1. Review questions"
The release owner should answer five questions without opening an
undocumented terminal session: what source produced the image; what
firmware was included; which devices were actually tested; how the
installed system is updated; and how the previous boot pair is restored.
If an answer depends on an uncommitted local file, the release is not
reproducible yet.

.H1 "Appendix A — Repository source map"
.TS
box tab(|) allbox;
l l l.
Area|Primary path|Review question
_
Build|Makefile|What inputs produce this artifact?
Kernel|kernel/|Is the needed driver and dependency enabled?
Early userspace|src/keel/|How does PID 1 find and enter the root?
Runtime init|rootfs/etc/rc|What starts automatically?
Accounts|rootfs/etc/passwd, shadow|Which accounts are usable?
Networking|rootfs/sbin/core7wifi|How is Wi-Fi controlled?
Updates|rootfs/sbin/core7-update|What is replaced on the ESP?
Firmware|scripts/stage-firmware.sh|Where did blobs come from?
Boot|scripts/core7-grub*.cfg|Which kernel and initrd are loaded?
Docs|docs/|What is the operator-facing contract?
.TE

.H1 "Appendix B — External references and licenses"
The editorial structure of this manual follows the organization of the
\fIFreeBSD Handbook\fR: a preface, intended audience, conventions,
parts, chapters, and chapter synopses. The reference is:

.CODE "https://docs.freebsd.org/en/books/handbook/"

The figures are reproduced only as technical references and converted to
grayscale for the print-oriented PDF:

.TS
box tab(|) allbox;
l l l.
Figure|Attribution
_
Linux startup process|ScotXW, CC BY-SA 3.0
wpa_supplicant architecture|Official project documentation
Full TLS 1.2 handshake|Fleshgrinder, public domain
Netfilter packet flow|Jan Engelhardt, CC BY-SA 3.0
.TE

.CODE "Linux startup: https://commons.wikimedia.org/wiki/File:Linux_startup_process_wip.svg
wpa_supplicant: https://www.w1.fi/wpa_supplicant/devel/
TLS handshake: https://commons.wikimedia.org/wiki/File:Full_TLS_1.2_Handshake.svg
Netfilter flow: https://commons.wikimedia.org/wiki/File:Netfilter-packet-flow.svg"

The surrounding explanations, Core7 commands, source paths, and status
statements are Core7 repository documentation. External figures do not
constitute a claim that Core7 implements every component shown in them.

.H1 "Appendix C — Glossary"
.TERM "ESP"
EFI System Partition. The FAT filesystem from which UEFI firmware loads
the bootloader and Core7 boot artifacts.
.TERM "initramfs"
The temporary root filesystem loaded with the kernel. Core7 uses it for
early mounts, device discovery, module loading, and the root transition.
.TERM "Keel"
The Core7 early-userspace init implementation that runs as PID 1 before
the installed root filesystem is entered.
.TERM "nl80211"
The Linux kernel netlink interface used by modern wireless control tools
and wpa_supplicant drivers.
.TERM "rootfs"
The filesystem tree mounted as the system root after the initramfs handoff.
.TERM "SNTP"
The Simple Network Time Protocol used for a lightweight clock
synchronisation request.
.TERM "UEFI"
The firmware interface used by the Core7 boot path on x86_64 systems.

.so docs/CORE7_Implementation_Reference_1.ms
.so docs/CORE7_Implementation_Reference_2.ms

.ce 1
\fBEnd of Core7 Platform Reference Manual\fR
