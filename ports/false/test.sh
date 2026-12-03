#!/bin/sh
# Behavioural test for the core7 false(1) port.

set -eu

FALSE=${1:?usage: test.sh path-to-false}

if "$FALSE"; then
	echo "false: returned zero" >&2
	exit 1
fi

echo "false: all tests passed"
