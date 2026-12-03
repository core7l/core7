#!/bin/sh

set -eu

CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TOYBOX_VERSION=${TOYBOX_VERSION:-0.8.12}
TOYBOX_SHA256=${TOYBOX_SHA256:-ad88a921133ae2231d9f2df875ec0bd42af4429145caea7d7db9e02208a6fd2e}
DIST="$CORE7_ROOT/dist"
VENDOR="$CORE7_ROOT/vendor/toybox/$TOYBOX_VERSION"
TARBALL="$DIST/toybox-$TOYBOX_VERSION.tar.gz"
URL="https://landley.net/toybox/downloads/toybox-$TOYBOX_VERSION.tar.gz"

if [ "${1:-}" = "--check" ]; then
	test -f "$VENDOR/Makefile" || {
		printf 'sync-toybox: missing source (run scripts/sync-toybox.sh)\n' >&2
		exit 1
	}
	exit 0
fi

mkdir -p "$DIST" "$(dirname -- "$VENDOR")"
if [ ! -f "$TARBALL" ]; then
	curl -fL --retry 2 "$URL" -o "$TARBALL.part"
	mv "$TARBALL.part" "$TARBALL"
fi
printf '%s  %s\n' "$TOYBOX_SHA256" "$TARBALL" | sha256sum -c -

TEMP=$(mktemp -d "$VENDOR.tmp.XXXXXX")
trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
tar -xzf "$TARBALL" -C "$TEMP" --strip-components=1
rm -rf "$VENDOR"
mv "$TEMP" "$VENDOR"
trap - EXIT HUP INT TERM
printf 'sync-toybox: vendor/toybox/%s ready\n' "$TOYBOX_VERSION"
