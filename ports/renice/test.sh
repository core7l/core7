#!/bin/sh
set -eu

RENICE=${1:?usage: test.sh path-to-renice}

"$RENICE" -n 0 -p $$ >/dev/null
echo "renice: all tests passed"
