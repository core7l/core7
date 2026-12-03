#!/bin/sh
set -eu

TEE=${1:?usage: test.sh path-to-tee}
tmp=$(mktemp -d "${TMPDIR:-/tmp}/core7-tee.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

[ "$(printf 'hello\n' | "$TEE" "$tmp/out")" = hello ]
[ "$(cat "$tmp/out")" = hello ]
printf 'again\n' | "$TEE" -a "$tmp/out" >/dev/null
[ "$(cat "$tmp/out")" = "$(printf 'hello\nagain')" ]
echo "tee: all tests passed"
