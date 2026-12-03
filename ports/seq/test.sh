#!/bin/sh
set -eu

SEQ=${1:?usage: test.sh path-to-seq}
expected=$(printf '1\n2\n3')

[ "$("$SEQ" 1 3)" = "$expected" ]
[ "$("$SEQ" -s, 1 3)" = '1,2,3' ]
echo "seq: all tests passed"
