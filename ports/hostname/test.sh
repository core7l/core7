#!/bin/sh
set -eu

HOSTNAME=${1:?usage: test.sh path-to-hostname}

[ -n "$("$HOSTNAME")" ]
echo "hostname: all tests passed"
