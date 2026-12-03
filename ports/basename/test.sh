#!/bin/sh
set -eu

BASENAME=${1:?usage: test.sh path-to-basename}

[ "$("$BASENAME" /usr/bin/core7)" = core7 ]
[ "$("$BASENAME" /)" = / ]
echo "basename: all tests passed"
