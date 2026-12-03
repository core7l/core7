#!/bin/sh
set -eu

COMM=${1:?usage: test.sh path-to-comm}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-comm.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
printf 'a\nb\n' > "$tmp/one"
printf 'b\nc\n' > "$tmp/two"

expected=$(printf 'a\n\t\tb\n\tc')
[ "$("$COMM" "$tmp/one" "$tmp/two")" = "$expected" ]
echo "comm: all tests passed"
