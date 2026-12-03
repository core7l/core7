#!/bin/sh
set -eu

DIRNAME=${1:?usage: test.sh path-to-dirname}

[ "$("$DIRNAME" /usr/bin/core7)" = /usr/bin ]
[ "$("$DIRNAME" core7)" = . ]
[ "$("$DIRNAME" /)" = / ]
echo "dirname: all tests passed"
