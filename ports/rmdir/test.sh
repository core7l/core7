#!/bin/sh
# Behavioural test for the core7 rmdir(1) port.

set -eu

RMDIR_CMD=${1:?usage: test.sh path-to-rmdir}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-rmdir.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

fail()
{
	echo "rmdir: $*" >&2
	exit 1
}

mkdir "$tmp/one"
"$RMDIR_CMD" "$tmp/one" || fail "could not remove empty directory"
[ ! -e "$tmp/one" ] || fail "directory still exists"

mkdir -p "$tmp/parent/child"
(
	cd "$tmp"
	"$RMDIR_CMD" -p parent/child
) || fail "-p failed"
[ ! -e "$tmp/parent" ] || fail "-p left parents behind"

mkdir "$tmp/full"
touch "$tmp/full/file"
if "$RMDIR_CMD" "$tmp/full" 2>/dev/null; then
	fail "removed a non-empty directory"
fi
[ -d "$tmp/full" ] || fail "non-empty directory was removed"

echo "rmdir: all tests passed"
