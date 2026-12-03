#!/bin/sh
set -eu

EXPAND=${1:?usage: test.sh path-to-expand}

[ "$(printf 'a\tb\n' | "$EXPAND" -t 4)" = "$(printf 'a   b')" ]
echo "expand: all tests passed"
