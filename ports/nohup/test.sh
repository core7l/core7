#!/bin/sh
set -eu

NOHUP=${1:?usage: test.sh NOHUP}
WORK=$(mktemp -d "${TMPDIR:-/tmp}/nohup-test.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

cd "$WORK"
test "$("$NOHUP" sh -c 'echo nohup-ok')" = nohup-ok
test ! -e nohup.out
