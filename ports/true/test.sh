#!/bin/sh
# Behavioural test for the core7 true(1) port.

set -eu

TRUE=${1:?usage: test.sh path-to-true}

if ! "$TRUE"; then
	echo "true: returned non-zero" >&2
	exit 1
fi

echo "true: all tests passed"
