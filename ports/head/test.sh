#!/bin/sh
set -eu

HEAD=${1:?usage: test.sh path-to-head}
expected=$(printf 'one\ntwo')

[ "$(printf 'one\ntwo\nthree\n' | "$HEAD" -n 2)" = "$expected" ]
[ "$(printf 'one\ntwo\n' | "$HEAD")" = "$expected" ]
echo "head: all tests passed"
