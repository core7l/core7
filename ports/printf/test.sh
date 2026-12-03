#!/bin/sh
set -eu

PRINTF=${1:?usage: test.sh path-to-printf}

[ "$("$PRINTF" '%s:%d:%b' hello 7 'ok\n')" = 'hello:7:ok' ]
echo "printf: all tests passed"
