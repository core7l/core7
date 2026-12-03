#!/bin/sh
set -eu

SHELL_BIN=${1:?usage: test.sh SHELL}

test "$($SHELL_BIN -c 'printf "%s" "$((2 + 3))"')" = 5
test "$($SHELL_BIN -c 'value=ok; printf "%s" "$value"')" = ok
test "$($SHELL_BIN -c 'printf "%s" "$1"' sh argument)" = argument
test "$($SHELL_BIN -c 'if test -x /bin/sh; then printf yes; fi')" = yes

printf 'ksh: all tests passed\n'
