#!/bin/sh
set -eu

WHAT=${1:?usage: test.sh path-to-what}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-what.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
printf 'prefix @(#)core7 1.0 suffix\n' > "$tmp/input"

"$WHAT" "$tmp/input" | grep -q 'core7 1.0'
echo "what: all tests passed"
