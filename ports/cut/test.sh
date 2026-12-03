#!/bin/sh
set -eu

CUT=${1:?usage: test.sh path-to-cut}

[ "$(printf 'a:b:c\n' | "$CUT" -d: -f2)" = b ]
[ "$(printf 'abc\n' | "$CUT" -c2)" = b ]
[ "$(printf 'a:b:c\n' | "$CUT" -d: -f1,3)" = a:c ]
echo "cut: all tests passed"
