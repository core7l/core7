#!/bin/sh
set -eu

TR=${1:?usage: test.sh path-to-tr}

[ "$(printf 'abc\n' | "$TR" 'a-c' 'A-C')" = ABC ]
[ "$(printf 'a1b2\n' | "$TR" -d '0-9')" = ab ]
echo "tr: all tests passed"
