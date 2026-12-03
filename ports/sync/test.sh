#!/bin/sh
# Behavioural test for the core7 sync(1) port.

set -eu

SYNC=${1:?usage: test.sh path-to-sync}

"$SYNC" || {
	echo "sync: returned non-zero" >&2
	exit 1
}

echo "sync: all tests passed"
