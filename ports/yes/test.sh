#!/bin/sh
set -eu

YES=${1:?usage: test.sh path-to-yes}
expected=$(printf 'ok\nok\nok')

[ "$(timeout 1s "$YES" ok | head -n 3)" = "$expected" ]
echo "yes: all tests passed"
