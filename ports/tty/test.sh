#!/bin/sh
set -eu

TTY=${1:?usage: test.sh path-to-tty}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-tty.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

if printf x | "$TTY" > "$tmp/out"; then
	echo "tty: pipe was reported as a tty" >&2
	exit 1
fi
grep -q 'not a tty' "$tmp/out"
echo "tty: all tests passed"
