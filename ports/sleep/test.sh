#!/bin/sh
# Behavioural test for the core7 sleep(1) port.

set -eu

SLEEP=${1:?usage: test.sh path-to-sleep}

fail()
{
	echo "sleep: $*" >&2
	exit 1
}

start=$(date +%s%N)
"$SLEEP" 0.1 || fail "sleep 0.1 failed"
end=$(date +%s%N)
elapsed=$(( (end - start) / 1000000 ))
[ "$elapsed" -ge 90 ] || fail "slept only ${elapsed}ms"

"$SLEEP" 0 || fail "sleep 0 failed"

if "$SLEEP" notanumber 2>/dev/null; then
	fail "accepted an invalid duration"
fi

if "$SLEEP" 2>/dev/null; then
	fail "accepted a missing argument"
fi

echo "sleep: all tests passed"
