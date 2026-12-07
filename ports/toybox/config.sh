#!/bin/sh

set -eu

SOURCE=${1:?usage: config.sh TOYBOX_SOURCE}
cd "$SOURCE"
for command in CP DD DF DMESG DHCP FDISK FIND GREP IFCONFIG LS MOUNT MV PARTPROBE RM ROUTE SED STAT TAR TIMEOUT UMOUNT; do
	sed -i "s/^# CONFIG_$command is not set/CONFIG_$command=y/" .config
done
# System administration and inspection applets exposed by the base image.
# halt, poweroff and nc are OLDTOY aliases and have no separate config symbol.
for command in UNAME POWEROFF REBOOT HALT PS FREE DATE UPTIME TOP LOGIN SU GETTY PASSWD USERADD USERDEL GROUPADD KILLALL MKTEMP CHMOD CHOWN CHGRP DU CPIO CLEAR OD MD5SUM SHA1SUM BASE64 NETSTAT PING WGET NC GUNZIP ZCAT; do
	sed -i "s/^# CONFIG_$command is not set/CONFIG_$command=y/" .config
done
# These optional tools include Linux UAPI headers that are deliberately not
# part of Core7's musl-only sysroot and are not needed by the baseline image.
for command in BLKDISCARD BLOCKDEV BRCTL CHATTR DHCP6 DHCPD EJECT FSFREEZE GPIODETECT GPIOFIND GPIOINFO GPIOGET GPIOSET HWCLOCK I2CDETECT I2CDUMP I2CGET I2CSET I2CTRANSFER IP LOSETUP LSATTR MIX NBD_CLIENT NSENTER OPENVT RFKILL TUNCTL VCONFIG; do
	sed -i "s/^CONFIG_$command=y/# CONFIG_$command is not set/" .config
done
