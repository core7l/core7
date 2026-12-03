#!/bin/sh
set -eu

FMT=${1:?usage: test.sh path-to-fmt}

printf 'one two three four\n' | "$FMT" -w 10 | awk 'length > 10 { exit 1 }'
echo "fmt: all tests passed"
