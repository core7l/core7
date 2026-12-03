#!/bin/sh
set -eu

UNIQ=${1:?usage: test.sh path-to-uniq}
expected=$(printf 'a\nb\na')

[ "$(printf 'a\na\nb\nb\na\n' | "$UNIQ")" = "$expected" ]
echo "uniq: all tests passed"
