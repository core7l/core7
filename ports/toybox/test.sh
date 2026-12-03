#!/bin/sh

set -eu

TOYBOX=${1:?usage: test.sh TOYBOX}
test -x "$TOYBOX"
version=$("$TOYBOX" --version)
test "$version" = "toybox 0.8.12"
"$TOYBOX" ls / >/tmp/core7-toybox-ls
"$TOYBOX" printf '%s\n' toybox-ok | "$TOYBOX" grep -q '^toybox-ok$'
printf 'toybox: all tests passed\n'
