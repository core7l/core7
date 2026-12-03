#!/bin/sh
set -eu

LOCALE=${1:?usage: test.sh path-to-locale}

"$LOCALE" -a >/dev/null
"$LOCALE" -m >/dev/null
echo "locale: all tests passed"
