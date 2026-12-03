#!/bin/sh
set -eu

CMP=${1:?usage: test.sh path-to-cmp}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-cmp.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
printf 'same\n' > "$tmp/one"
cp "$tmp/one" "$tmp/two"
"$CMP" "$tmp/one" "$tmp/two"
printf 'different\n' > "$tmp/two"
if "$CMP" "$tmp/one" "$tmp/two" >/dev/null 2>&1; then
	echo "cmp: equal files returned zero" >&2
	exit 1
fi
echo "cmp: all tests passed"
