#!/bin/sh
# Behavioural test for the core7 echo(1) port.

set -eu

ECHO=${1:?usage: test.sh path-to-echo}

fail()
{
	echo "echo: $*" >&2
	exit 1
}

[ "$("$ECHO" hello world)" = "hello world" ] || fail "plain output"
[ "$("$ECHO" -n hello)" = "hello" ] || fail "-n output"
[ "$("$ECHO" -e 'a\tb')" = "$(printf 'a\tb')" ] || fail "-e escapes"
[ "$("$ECHO" -E 'a\tb')" = 'a\tb' ] || fail "-E should not expand"
[ "$("$ECHO" -e 'a\cb')" = 'a' ] || fail "\\c should stop output"
[ "$("$ECHO" -x -n)" = "-x -n" ] || fail "unknown option fallback"

echo "echo: all tests passed"
