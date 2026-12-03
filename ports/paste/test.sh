#!/bin/sh
set -eu

PASTE=${1:?usage: test.sh path-to-paste}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-paste.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
printf 'a\nb\n' > "$tmp/one"
printf '1\n2\n' > "$tmp/two"

[ "$("$PASTE" -d, "$tmp/one" "$tmp/two")" = "$(printf 'a,1\nb,2')" ]
echo "paste: all tests passed"
