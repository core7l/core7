#!/bin/sh
set -eu

TOUCH=${1:?usage: test.sh path-to-touch}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-touch.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

"$TOUCH" "$tmp/file"
[ -f "$tmp/file" ]
echo "touch: all tests passed"
