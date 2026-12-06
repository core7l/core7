#!/bin/sh
# Smoke test for the Core7 fastfetch port.
set -eu

BIN=${1:?usage: test.sh BINARY}
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TMP=$(mktemp -d "${TMPDIR:-/tmp}/core7-fastfetch.XXXXXX")
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

"$BIN" --version | grep -q '^fastfetch '

mkdir -p "$TMP/.config/fastfetch"
cp "$HERE/files/config.jsonc" "$HERE/files/core7.txt" "$TMP/.config/fastfetch/"
HOME="$TMP" "$BIN" --config "$TMP/.config/fastfetch/config.jsonc" \
	--logo "$TMP/.config/fastfetch/core7.txt" > "$TMP/out"
grep -q 'core7' "$TMP/out"
grep -q 'OS ' "$TMP/out"
printf 'fastfetch: all tests passed\n'
