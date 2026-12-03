#!/bin/sh
set -eu

REV=${1:?usage: test.sh path-to-rev}

[ "$(printf 'abc\n' | "$REV")" = cba ]
echo "rev: all tests passed"
