#!/bin/sh
set -eu

FOLD=${1:?usage: test.sh path-to-fold}
expected=$(printf '123\n456')

[ "$(printf '123456\n' | "$FOLD" -w 3)" = "$expected" ]
echo "fold: all tests passed"
