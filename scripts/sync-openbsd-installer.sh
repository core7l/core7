#!/bin/sh

# Fetch the upstream OpenBSD ramdisk installer sources used by the installer port.
set -eu

CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
OPENBSD_COMMIT=${OPENBSD_INSTALLER_COMMIT:-f41179a5d9c0e5057fe52ec6e7b5c06ddfb2b30d}
INSTALL_SUB_SHA256=${INSTALL_SUB_SHA256:-f57750b3bdf8e99843814ef6991cafc45285042fce31b13f59ce66a62d72de27}
INSTALL_MD_SHA256=${INSTALL_MD_SHA256:-6c0220da392292dfa34b8aa8bfd37b97a94fb964207c223ef6f9b6a903c47cf2}
DOT_PROFILE_SHA256=${DOT_PROFILE_SHA256:-925fcc92d671714fedb1f5cc5b2a08839e84b894d25396645cea373119241b82}
DIST="$CORE7_ROOT/dist"
VENDOR="$CORE7_ROOT/vendor/openbsd-installer/$OPENBSD_COMMIT"
mkdir -p "$DIST" "$(dirname -- "$VENDOR")"
TEMP=$(mktemp -d "$VENDOR.tmp.XXXXXX")
trap 'rm -rf "$TEMP"' EXIT HUP INT TERM

if [ "${1:-}" = "--check" ]; then
	for file in install.sub install.md dot.profile; do
		test -f "$VENDOR/$file" || {
			printf 'sync-openbsd-installer: missing %s\n' "$VENDOR/$file" >&2
			exit 1
		}
	done
	exit 0
fi

base="https://raw.githubusercontent.com/openbsd/src/$OPENBSD_COMMIT"
curl -fL --retry 2 "$base/distrib/miniroot/install.sub" -o "$TEMP/install.sub"
curl -fL --retry 2 "$base/distrib/amd64/common/install.md" -o "$TEMP/install.md"
curl -fL --retry 2 "$base/distrib/miniroot/dot.profile" -o "$TEMP/dot.profile"

printf '%s  %s\n' "$INSTALL_SUB_SHA256" "$TEMP/install.sub" | sha256sum -c -
printf '%s  %s\n' "$INSTALL_MD_SHA256" "$TEMP/install.md" | sha256sum -c -
printf '%s  %s\n' "$DOT_PROFILE_SHA256" "$TEMP/dot.profile" | sha256sum -c -

rm -rf "$VENDOR"
mv "$TEMP" "$VENDOR"
trap - EXIT HUP INT TERM
printf 'sync-openbsd-installer: vendor/openbsd-installer/%s ready\n' "$OPENBSD_COMMIT"
