#!/bin/sh
set -eu

PRINTENV=${1:?usage: test.sh path-to-printenv}

[ "$(CORE7_PRINTENV=ok "$PRINTENV" CORE7_PRINTENV)" = ok ]
echo "printenv: all tests passed"
