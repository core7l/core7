#!/bin/sh
set -eu

CSH=${1:?usage: test.sh CSH}

test "$("$CSH" -f -c 'echo hello')" = hello
test "$("$CSH" -f -c 'set value = ok; echo $value')" = ok
test "$("$CSH" -f -c '@ value = 5 + 2; echo $value')" = 7
test "$("$CSH" -f -c 'if (1) echo yes')" = yes
test "$("$CSH" -f -c 'echo /bin/sh' | sed 's#.*/##')" = sh
test "$("$CSH" -f -c 'echo ~' | grep -c '^/')" = 1
