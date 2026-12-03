#!/bin/sh
set -eu

HERE=$(cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(cd -- "$HERE/.." && pwd)
CPM=${CPM:-"$OS_ROOT/build/host/cpm"}
REPO=${CPM_REPO:-"$OS_ROOT/dist/cpm/repo"}
VERSION=${CPM_VERSION:-7.6-1}
PORTS=$(find "$OS_ROOT/ports" -mindepth 2 -maxdepth 2 -name Makefile \
	-print | sed 's#^.*/ports/##; s#/Makefile$##' | LC_ALL=C sort)

test -x "$CPM" || {
	printf 'build-cpm-repo: missing %s (run make cpm first)\n' "$CPM" >&2
	exit 1
}
mkdir -p "$(dirname -- "$REPO")"
TEMP=$(mktemp -d "${REPO}.tmp.XXXXXX")
trap 'rm -rf "$TEMP"' EXIT HUP INT TERM

printf '# core7 cpm repository\n# name version archive size\n' > "$TEMP/INDEX"
for port in $PORTS; do
	stage=$(mktemp -d "$TEMP/stage.XXXXXX")
	make -s -C "$OS_ROOT/ports/$port" install DESTDIR="$stage"
	archive="$TEMP/$port-$VERSION.cpm"
	"$CPM" pack "$port" "$VERSION" "$stage" "$archive"
	size=$(wc -c < "$archive")
	printf '%s %s %s %s\n' "$port" "$VERSION" "$(basename -- "$archive")" "$size" \
		>> "$TEMP/INDEX"
	rm -rf "$stage"
done
rm -rf "$REPO"
mv "$TEMP" "$REPO"
trap - EXIT HUP INT TERM
printf 'build-cpm-repo: wrote %s packages to %s\n' "$(printf '%s\n' "$PORTS" | wc -l)" "$REPO"
