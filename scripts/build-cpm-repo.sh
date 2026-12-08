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

printf '# core7 cpm repository\n# name version archive size sha256\n' > "$TEMP/INDEX"
PACKAGE_COUNT=0
for port in $PORTS; do
	if grep -Eq '^NO_PACKAGE[[:space:]]*=[[:space:]]*yes[[:space:]]*$' \
	    "$OS_ROOT/ports/$port/Makefile"; then
		printf 'build-cpm-repo: skipping boot-only port %s\n' "$port" >&2
		continue
	fi
	stage=$(mktemp -d "$TEMP/stage.XXXXXX")
	make -s -C "$OS_ROOT/ports/$port" install DESTDIR="$stage"
	archive="$TEMP/$port-$VERSION.cpm"
	"$CPM" pack "$port" "$VERSION" "$stage" "$archive"
	size=$(wc -c < "$archive")
	digest=$(sha256sum "$archive" | awk '{print $1}')
	printf '%s %s %s %s %s\n' "$port" "$VERSION" "$(basename -- "$archive")" "$size" "$digest" \
		>> "$TEMP/INDEX"
	PACKAGE_COUNT=$((PACKAGE_COUNT + 1))
	rm -rf "$stage"
done
rm -rf "$REPO"
mv "$TEMP" "$REPO"
trap - EXIT HUP INT TERM

if [ -n "${CPM_SIGNING_KEY:-}" ]; then
	command -v openssl >/dev/null 2>&1 || {
		printf 'build-cpm-repo: openssl is required to sign INDEX\n' >&2
		exit 1
	}
	[ -f "$CPM_SIGNING_KEY" ] || {
		printf 'build-cpm-repo: signing key not found: %s\n' "$CPM_SIGNING_KEY" >&2
		exit 1
	}
	openssl dgst -sha256 -sign "$CPM_SIGNING_KEY" \
		-out "$REPO/INDEX.sig" "$REPO/INDEX"
else
	printf 'build-cpm-repo: warning: INDEX is unsigned; set CPM_SIGNING_KEY for release output\n' >&2
fi
printf 'build-cpm-repo: wrote %s packages to %s\n' "$PACKAGE_COUNT" "$REPO"
