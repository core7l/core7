#!/bin/sh
# Fetch the pinned fastfetch source used by the Core7 fetch port.
set -eu

CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
FASTFETCH_VERSION=${FASTFETCH_VERSION:-2.71.0}
FASTFETCH_SHA256=${FASTFETCH_SHA256:-e71d93de41e8e4b2554c36d2ae51758112a21ecf3a8c98605a2c689251e62987}
DIST="$CORE7_ROOT/dist"
VENDOR="$CORE7_ROOT/vendor/fastfetch/$FASTFETCH_VERSION"
TARBALL="$DIST/fastfetch-$FASTFETCH_VERSION.tar.gz"
URL="https://github.com/fastfetch-cli/fastfetch/archive/refs/tags/$FASTFETCH_VERSION.tar.gz"

if [ "${1:-}" = "--check" ]; then
	test -f "$VENDOR/CMakeLists.txt" || {
		printf 'sync-fastfetch: missing source (run scripts/sync-fastfetch.sh)\n' >&2
		exit 1
	}
	exit 0
fi

mkdir -p "$DIST" "$(dirname -- "$VENDOR")"
if [ ! -f "$TARBALL" ]; then
	printf 'sync-fastfetch: downloading %s\n' "$URL"
	curl -fL --retry 2 "$URL" -o "$TARBALL.part"
	mv "$TARBALL.part" "$TARBALL"
fi
printf '%s  %s\n' "$FASTFETCH_SHA256" "$TARBALL" | sha256sum -c -

TEMP=$(mktemp -d "$VENDOR.tmp.XXXXXX")
trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
tar -xzf "$TARBALL" -C "$TEMP" --strip-components=1
rm -rf "$VENDOR"
mv "$TEMP" "$VENDOR"
trap - EXIT HUP INT TERM
printf 'sync-fastfetch: vendor/fastfetch/%s ready\n' "$FASTFETCH_VERSION"
