#!/bin/sh
set -eu

JOT=${1:?usage: test.sh JOT}

test "$("$JOT" 5 | tr '\n' ' ')" = "1 2 3 4 5 "
test "$("$JOT" 3 10 | tr '\n' ' ')" = "10 11 12 "
test "$("$JOT" 4 1 7 | tr '\n' ' ')" = "1 3 5 7 "
test "$("$JOT" -s, 3)" = "1,2,3"
