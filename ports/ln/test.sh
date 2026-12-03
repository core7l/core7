#!/bin/sh
set -eu

LN=${1:?usage: test.sh path-to-ln}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-ln.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

printf data > "$tmp/source"
"$LN" "$tmp/source" "$tmp/hard"
[ "$(cat "$tmp/hard")" = data ]
"$LN" -s source "$tmp/symbolic"
[ "$(readlink "$tmp/symbolic")" = source ]
echo "ln: all tests passed"
