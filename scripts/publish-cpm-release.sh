#!/bin/sh
set -eu

HERE=$(cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(cd -- "$HERE/.." && pwd)
GH_REPO=${CPM_GITHUB_REPO:-core7l/core7-packages}
VERSION=${CPM_VERSION:-7.6-1}
TAG=${CPM_RELEASE_TAG:-v$VERSION}
TEMP=$(mktemp -d /tmp/core7-cpm-release.XXXXXX)
REPO="$TEMP/repo"
trap 'rm -rf "$TEMP"' EXIT HUP INT TERM

command -v gh >/dev/null 2>&1 || {
	printf 'publish-cpm-release: gh is required\n' >&2
	exit 1
}
[ -n "${CPM_SIGNING_KEY:-}" ] || {
	printf 'publish-cpm-release: CPM_SIGNING_KEY is required\n' >&2
	exit 1
}
[ -f "$CPM_SIGNING_KEY" ] || {
	printf 'publish-cpm-release: signing key not found: %s\n' "$CPM_SIGNING_KEY" >&2
	exit 1
}
gh release view "$TAG" --repo "$GH_REPO" >/dev/null 2>&1 && {
	printf 'publish-cpm-release: release already exists: %s\n' "$TAG" >&2
	exit 1
}

CPM_REPO="$REPO" CPM_VERSION="$VERSION" CPM_SIGNING_KEY="$CPM_SIGNING_KEY" \
	make -C "$OS_ROOT" packages
(
	cd "$REPO"
	sha256sum ./*.cpm > SHA256SUMS
)

gh release create "$TAG" --repo "$GH_REPO" --title "Core7 packages $VERSION" \
	--latest --notes "Core7 x86_64-linux-musl packages for $VERSION." \
	"$REPO/INDEX" "$REPO/INDEX.sig" "$REPO/SHA256SUMS" "$REPO"/*.cpm
printf 'publish-cpm-release: published %s to %s\n' "$TAG" "$GH_REPO"
