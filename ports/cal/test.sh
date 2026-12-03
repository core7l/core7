#!/bin/sh
set -eu

CAL=${1:?usage: test.sh path-to-cal}

"$CAL" 1 2024 | grep -q 'January'
echo "cal: all tests passed"
