#!/bin/sh
# Fetch the pinned upstream oksh source used for the Core7 /bin/sh port.
set -eu

CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
OKSH_COMMIT=${OKSH_COMMIT:-15f69e430e27eebee4dd9eb5c1fd570804ab15bd}
OKSH_SHA256=${OKSH_SHA256:-bd35eff59e5354f5c1f145e6f7c3e0bd87bad872bba7c28c6aa4304177373c6e}
DIST="$CORE7_ROOT/dist"
VENDOR="$CORE7_ROOT/vendor/oksh/7.9"
TARBALL="$DIST/oksh-$OKSH_COMMIT.tar.gz"
URL="https://codeload.github.com/ibara/oksh/tar.gz/$OKSH_COMMIT"

if [ "${1:-}" = "--check" ]; then
	[ -f "$VENDOR/configure" ] || {
		printf 'sync-oksh: missing vendor/oksh/7.9 (run without --check)\n' >&2
		exit 1
	}
	exit 0
fi

mkdir -p "$DIST" "$(dirname -- "$VENDOR")"
if [ ! -f "$TARBALL" ]; then
	printf 'sync-oksh: fetching pinned oksh commit %s\n' "$OKSH_COMMIT" >&2
	curl -fL --retry 2 -o "$TARBALL.part" "$URL"
	mv "$TARBALL.part" "$TARBALL"
fi
printf '%s  %s\n' "$OKSH_SHA256" "$TARBALL" | sha256sum -c -

TEMP=$(mktemp -d "$VENDOR.tmp.XXXXXX")
trap 'rm -rf "$TEMP"' EXIT HUP INT TERM
tar -xzf "$TARBALL" -C "$TEMP" --strip-components=1
rm -rf "$VENDOR"
mv "$TEMP" "$VENDOR"
trap - EXIT HUP INT TERM
printf 'sync-oksh: vendor/oksh/7.9 ready\n'
