#!/bin/sh
set -eu

KILL=${1:?usage: test.sh path-to-kill}

"$KILL" -0 $$
echo "kill: all tests passed"
