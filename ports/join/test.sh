#!/bin/sh
set -eu

JOIN=${1:?usage: test.sh JOIN}
WORK=$(mktemp -d "${TMPDIR:-/tmp}/join-test.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

printf '1 alpha\n2 beta\n' >"$WORK/a"
printf '1 one\n3 three\n' >"$WORK/b"

test "$("$JOIN" "$WORK/a" "$WORK/b")" = "1 alpha one"
test "$("$JOIN" -a1 -a2 "$WORK/a" "$WORK/b" | wc -l)" = 3
