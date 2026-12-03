#!/bin/sh
set -eu

ENV_CMD=${1:?usage: test.sh path-to-env}

[ "$("$ENV_CMD" CORE7_ENV=ok /bin/sh -c 'printf %s "$CORE7_ENV"')" = ok ]
[ "$(CORE7_ENV=bad "$ENV_CMD" -i /bin/sh -c 'printf %s "${CORE7_ENV-}"')" = "" ]
echo "env: all tests passed"
