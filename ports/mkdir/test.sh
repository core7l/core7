#!/bin/sh
set -eu

MKDIR=${1:?usage: test.sh path-to-mkdir}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-mkdir.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

"$MKDIR" -p "$tmp/a/b"
[ -d "$tmp/a/b" ]
"$MKDIR" -m 750 "$tmp/mode"
[ "$(stat -c %a "$tmp/mode")" = 750 ]
echo "mkdir: all tests passed"
