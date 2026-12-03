#!/bin/sh
set -eu

MESG=${1:?usage: test.sh path-to-mesg}

if printf x | "$MESG" y >/dev/null 2>&1; then
	echo "mesg: pipe unexpectedly accepted a tty operation" >&2
	exit 1
fi
echo "mesg: all tests passed"
