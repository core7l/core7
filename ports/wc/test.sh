#!/bin/sh
set -eu

WC=${1:?usage: test.sh path-to-wc}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-wc.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
printf 'one two\nthree\n' > "$tmp/input"

[ "$("$WC" -l "$tmp/input" | awk '{print $1}')" = 2 ]
[ "$("$WC" -w "$tmp/input" | awk '{print $1}')" = 3 ]
echo "wc: all tests passed"
