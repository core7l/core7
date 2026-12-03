#!/bin/sh
# Behavioural test for the core7 pwd(1) port.

set -eu

PWD_CMD=${1:?usage: test.sh path-to-pwd}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-pwd.XXXXXX")
trap 'rmdir "$tmp" 2>/dev/null || true' EXIT

mkdir "$tmp/sub"
expected=$(cd "$tmp/sub" && pwd -P)
actual=$(cd "$tmp/sub" && "$PWD_CMD")
[ "$actual" = "$expected" ] || {
	echo "pwd: got '$actual', expected '$expected'" >&2
	exit 1
}

echo "pwd: all tests passed"
