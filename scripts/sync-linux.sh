#!/bin/sh
# Fetch and unpack the pinned Linux kernel source used by Core7.
set -eu

CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
LINUX_VERSION=${LINUX_VERSION:-6.6.21}
LINUX_SHA256=${LINUX_SHA256:-ee0b430148da94d2b13608b8d80b007b7d281dc90e3f19b63cf9a9943810e457}
DIST="$CORE7_ROOT/dist"
VENDOR="$CORE7_ROOT/vendor/linux/$LINUX_VERSION"
TARBALL="$DIST/linux-$LINUX_VERSION.tar.xz"
URL="https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-$LINUX_VERSION.tar.xz"

if [ "${1:-}" = "--check" ]; then
	test -f "$VENDOR/Makefile" || {
		printf 'sync-linux: missing source (run scripts/sync-linux.sh)\n' >&2
		exit 1
	}
	exit 0
fi

mkdir -p "$DIST" "$(dirname -- "$VENDOR")"
if [ ! -f "$TARBALL" ]; then
	printf 'sync-linux: downloading %s\n' "$URL"
	curl -fL --retry 2 "$URL" -o "$TARBALL.part"
	mv "$TARBALL.part" "$TARBALL"
fi
printf '%s  %s\n' "$LINUX_SHA256" "$TARBALL" | sha256sum -c -

TEMP=$(mktemp -d "$VENDOR.tmp.XXXXXX")
trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
tar -xJf "$TARBALL" -C "$TEMP" --strip-components=1
rm -rf "$VENDOR"
mv "$TEMP" "$VENDOR"
trap - EXIT HUP INT TERM
printf 'sync-linux: vendor/linux/%s ready\n' "$LINUX_VERSION"
