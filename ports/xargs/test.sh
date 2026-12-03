#!/bin/sh
set -eu

XARGS=${1:?usage: test.sh path-to-xargs}

[ "$(printf 'one\ntwo\n' | "$XARGS" /bin/echo)" = 'one two' ]
echo "xargs: all tests passed"
