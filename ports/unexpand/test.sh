#!/bin/sh
set -eu

UNEXPAND=${1:?usage: test.sh path-to-unexpand}

[ "$(printf 'a       b\n' | "$UNEXPAND" -a)" = "$(printf 'a\tb')" ]
echo "unexpand: all tests passed"
