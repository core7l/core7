#!/bin/sh
set -eu

NICE=${1:?usage: test.sh NICE}

test "$("$NICE" -n 5 sh -c 'echo nice-ok')" = nice-ok
test "$("$NICE" sh -c 'echo default-ok')" = default-ok
