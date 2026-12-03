#!/bin/sh
set -eu

NL=${1:?usage: test.sh path-to-nl}

[ "$(printf 'one\ntwo\n' | "$NL" -ba | awk '{print $1}' | tr '\n' ' ')" = '1 2 ' ]
echo "nl: all tests passed"
