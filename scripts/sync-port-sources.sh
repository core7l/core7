#!/bin/sh
# Fetch the pinned upstream sources for the hardware ports.  The tarballs
# live in dist/ and the extracted trees in vendor/; both directories are
# generated and never committed.  A clean checkout is made reproducible by
# pinning every URL to an exact release or commit and checking SHA-256.
set -eu

CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
DIST="$CORE7_ROOT/dist"
VENDOR="$CORE7_ROOT/vendor"
TEMP=
CHECK=0

if [ "${1:-}" = "--check" ]; then
	CHECK=1
fi

cleanup()
{
	if [ -n "$TEMP" ]; then
		rm -rf "$TEMP"
	fi
}
trap cleanup EXIT HUP INT TERM

sync_archive()
{
	name=$1
	version=$2
	url=$3
	sha256=$4
	archive=$5
	sentinel=$6
	dest="$VENDOR/$name"

	if [ "$CHECK" = 1 ]; then
		[ -f "$dest/$sentinel" ] || {
			printf 'sync-port-sources: missing vendor/%s/%s\n' \
			    "$name" "$sentinel" >&2
			return 1
		}
		return 0
	fi

	mkdir -p "$DIST" "$VENDOR"
	if [ ! -f "$DIST/$archive" ]; then
		printf 'sync-port-sources: fetching %s\n' "$name-$version" >&2
		curl -fL --retry 2 -o "$DIST/$archive.part" "$url"
		mv -f "$DIST/$archive.part" "$DIST/$archive"
	fi
	printf '%s  %s\n' "$sha256" "$DIST/$archive" | sha256sum -c -

	TEMP=$(mktemp -d "$VENDOR/.$name.XXXXXX")
	case "$archive" in
	*.tar.gz) tar -xzf "$DIST/$archive" -C "$TEMP" --strip-components=1 ;;
	*.tar.bz2) tar -xjf "$DIST/$archive" -C "$TEMP" --strip-components=1 ;;
	*.tar.xz) tar -xJf "$DIST/$archive" -C "$TEMP" --strip-components=1 ;;
	*)
		printf 'sync-port-sources: unsupported archive: %s\n' \
		    "$archive" >&2
		exit 1
		;;
	esac
	rm -rf "$dest"
	mv "$TEMP" "$dest"
	TEMP=
	printf 'sync-port-sources: vendor/%s ready\n' "$name"
}

# Network, TLS, SSH, firewall and audio stack that is not part of the
# OpenBSD userland tree.
sync_archive openssl 3.3.2 \
	https://github.com/openssl/openssl/releases/download/openssl-3.3.2/openssl-3.3.2.tar.gz \
	2e8a40b01979afe8be0bbfb3de5dc1c6709fedb46d6c89c10da114ab5fc3d281 \
	openssl-3.3.2.tar.gz Configure
sync_archive curl 8.11.1 \
	https://curl.se/download/curl-8.11.1.tar.gz \
	a889ac9dbba3644271bd9d1302b5c22a088893719b72be3487bc3d401e5c4e80 \
	curl-8.11.1.tar.gz configure
sync_archive dropbear 2024.86 \
	https://matt.ucc.asn.au/dropbear/releases/dropbear-2024.86.tar.bz2 \
	e78936dffc395f2e0db099321d6be659190966b99712b55c530dd0a1822e0a5e \
	dropbear-2024.86.tar.bz2 configure
sync_archive nftables 1.1.1 \
	https://www.netfilter.org/projects/nftables/files/nftables-1.1.1.tar.xz \
	6358830f3a64f31e39b0ad421d7dadcd240b72343ded48d8ef13b8faf204865a \
	nftables-1.1.1.tar.xz configure
sync_archive iw 6.9 \
	https://mirrors.edge.kernel.org/pub/software/network/iw/iw-6.9.tar.gz \
	4c3194778b175d58442907d51d1977e7270fce5cbebff0eab11c45c1da287a4b \
	iw-6.9.tar.gz Makefile
sync_archive wpa_supplicant 2.11 \
	https://w1.fi/releases/wpa_supplicant-2.11.tar.gz \
	912ea06f74e30a8e36fbb68064d6cdff218d8d591db0fc5d75dee6c81ac7fc0a \
	wpa_supplicant-2.11.tar.gz wpa_supplicant/Makefile
sync_archive alsa-lib 1.2.13 \
	https://www.alsa-project.org/files/pub/lib/alsa-lib-1.2.13.tar.bz2 \
	8c4ff37553cbe89618e187e4c779f71a9bb2a8b27b91f87ed40987cc9233d8f6 \
	alsa-lib-1.2.13.tar.bz2 configure
sync_archive alsa-utils 1.2.13 \
	https://www.alsa-project.org/files/pub/utils/alsa-utils-1.2.13.tar.bz2 \
	1702a6b1cdf9ba3e996ecbc1ddcf9171e6808f5961d503d0f27e80ee162f1daa \
	alsa-utils-1.2.13.tar.bz2 configure
sync_archive libmnl 1.0.5 \
	https://www.netfilter.org/projects/libmnl/files/libmnl-1.0.5.tar.bz2 \
	274b9b919ef3152bfb3da3a13c950dd60d6e2bcd54230ffeca298d03b40d0525 \
	libmnl-1.0.5.tar.bz2 configure
sync_archive libnftnl 1.2.8 \
	https://www.netfilter.org/projects/libnftnl/files/libnftnl-1.2.8.tar.xz \
	37fea5d6b5c9b08de7920d298de3cdc942e7ae64b1a3e8b880b2d390ae67ad95 \
	libnftnl-1.2.8.tar.xz configure
sync_archive libnl-tiny 40493a65 \
	https://codeload.github.com/openwrt/libnl-tiny/tar.gz/40493a655d8caa2ccf5206dde1e733abe2920432 \
	a3f0456006b72352f0ccc9a653eb2428a03bc3ff3c6987a858b0c060ac19b181 \
	libnl-tiny-40493a65.tar.gz nl.c

printf 'sync-port-sources: all pinned sources present\n'
