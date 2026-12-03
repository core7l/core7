#!/bin/sh
set -eu

COLUMN=${1:?usage: test.sh path-to-column}

printf 'a b\nc d\n' | "$COLUMN" -t | awk 'NF != 2 { exit 1 }'
echo "column: all tests passed"
