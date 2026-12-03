#!/bin/sh
# Behavioural test for the core7 cat(1) port.  Usage: test.sh /path/to/cat

set -eu

CAT=${1:?usage: test.sh path-to-cat}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-cat.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

fail()
{
	echo "cat: $*" >&2
	exit 1
}

printf 'one\ntwo\n' > "$tmp/text"
printf 'A\377B\n' > "$tmp/binary"

"$CAT" "$tmp/text" > "$tmp/out"
cmp -s "$tmp/out" "$tmp/text" || fail "plain copy differs"

"$CAT" -n "$tmp/text" > "$tmp/out"
printf '     1\tone\n     2\ttwo\n' > "$tmp/expected"
cmp -s "$tmp/out" "$tmp/expected" || fail "-n output differs"

"$CAT" -b "$tmp/text" > "$tmp/out"
printf '     1\tone\n     2\ttwo\n' > "$tmp/expected"
cmp -s "$tmp/out" "$tmp/expected" || fail "-b output differs"

"$CAT" "$tmp/binary" > "$tmp/out"
cmp -s "$tmp/out" "$tmp/binary" || fail "binary copy differs"

"$CAT" - < "$tmp/text" > "$tmp/out"
cmp -s "$tmp/out" "$tmp/text" || fail "stdin copy differs"

printf 'one\ntwo\n' | "$CAT" > "$tmp/out"
cmp -s "$tmp/out" "$tmp/text" || fail "pipe copy differs"

"$CAT" "$tmp/text" "$tmp/text" > "$tmp/out"
cat "$tmp/text" "$tmp/text" > "$tmp/expected"
cmp -s "$tmp/out" "$tmp/expected" || fail "multiple files differ"

if "$CAT" "$tmp/missing" >"$tmp/out" 2>"$tmp/err"; then
	fail "missing file did not fail"
fi
grep -q 'No such file or directory' "$tmp/err" ||
    fail "missing file did not report an error"

if "$CAT" "$tmp" >"$tmp/out" 2>"$tmp/err"; then
	fail "directory did not fail"
fi
grep -qi 'is a directory' "$tmp/err" ||
    fail "directory did not report an error"

echo "cat: all tests passed"
