#!/bin/sh
# Stage a curated vendor-firmware set for the Core7 root image.
#
# Firmware is not redistributed in the source tree.  This script copies the
# hardware families that the embedded kernel drivers can use from a local
# firmware tree (usually /lib/firmware) and adds the signed wireless
# regulatory database.  Override the source with CORE7_FIRMWARE_SOURCE.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
SRC=${CORE7_FIRMWARE_SOURCE:-/lib/firmware}
DEST=${1:-"$OS_ROOT/firmware/staged"}
REGDB_VERSION=2026.09.03
REGDB_SHA256=b22e0901227b820cd1c280abe681a15b773a5103a5e10dc442e94ebb34cbf58d
TMP=$(mktemp -d "${TMPDIR:-/tmp}/core7-firmware.XXXXXX")
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

# Keep a previously staged regulatory database available for repeat/offline
# builds.  The database is still replaced whenever the source tree provides a
# newer local copy.
SAVED_REGDB="$TMP/regulatory.db"
SAVED_REGDB_SIG="$TMP/regulatory.db.p7s"
[ -f "$DEST/regulatory.db" ] && cp -a "$DEST/regulatory.db" "$SAVED_REGDB"
[ -f "$DEST/regulatory.db.p7s" ] && cp -a "$DEST/regulatory.db.p7s" "$SAVED_REGDB_SIG"

copy_dir()
{
	rel=$1
	[ -d "$SRC/$rel" ] || return 0
	mkdir -p "$DEST/$(dirname -- "$rel")"
	cp -a "$SRC/$rel" "$DEST/$rel"
}

copy_glob()
{
	pattern=$1
	dest=$2
	for file in "$SRC"/$pattern; do
		[ -e "$file" ] || [ -L "$file" ] || continue
		mkdir -p "$dest"
		cp -a "$file" "$dest/"
	done
}

if [ ! -d "$SRC" ] && [ -d /usr/lib/firmware ]; then
	SRC=/usr/lib/firmware
fi
if [ ! -d "$SRC" ]; then
	printf 'stage-firmware: firmware tree not found at %s\n' "$SRC" >&2
	printf 'stage-firmware: set CORE7_FIRMWARE_SOURCE to a licensed firmware tree\n' >&2
	exit 1
fi

rm -rf "$DEST"
mkdir -p "$DEST"

# Intel Wi-Fi and Bluetooth, Realtek, Qualcomm Atheros, MediaTek, Broadcom,
# and the common AMD/Intel GPU firmware families.
copy_dir intel/iwlwifi
copy_glob 'iwlwifi-*' "$DEST"
copy_glob '*.pnvm*' "$DEST"
copy_glob 'intel/ibt-*' "$DEST/intel"

for dir in rtl_nic rtl_bt rtlwifi rtw88 rtw89 ath10k ath11k mediatek \
    amdgpu i915 radeon brcm libertas mwl8k ath6k; do
	copy_dir "$dir"
done

# Older USB/PCI Wi-Fi adapters keep their firmware at the top level.
copy_glob 'ar9271.fw*' "$DEST"
copy_glob 'ar7010*.fw*' "$DEST"
copy_glob 'ar9170*.fw*' "$DEST"
copy_glob 'carl9170-1.fw*' "$DEST"
copy_glob 'htc_*.fw*' "$DEST"

# cfg80211 needs the signed regulatory database.  Prefer the local copy and
# fall back to the upstream release with a pinned checksum.
if [ -f "$SRC/regulatory.db" ]; then
	cp -a "$SRC/regulatory.db" "$DEST/"
	[ -f "$SRC/regulatory.db.p7s" ] && cp -a "$SRC/regulatory.db.p7s" "$DEST/"
	[ -f "$SRC/regulatory.db.p7s" ] || [ ! -f "$SAVED_REGDB_SIG" ] ||
		cp -a "$SAVED_REGDB_SIG" "$DEST/regulatory.db.p7s"
elif [ -f "$SAVED_REGDB" ]; then
	cp -a "$SAVED_REGDB" "$DEST/regulatory.db"
	[ -f "$SAVED_REGDB_SIG" ] && cp -a "$SAVED_REGDB_SIG" "$DEST/regulatory.db.p7s"
else
	tarball="$TMP/wireless-regdb-$REGDB_VERSION.tar.xz"
	url="https://www.kernel.org/pub/software/network/wireless-regdb/wireless-regdb-$REGDB_VERSION.tar.xz"
	printf 'stage-firmware: downloading %s\n' "$url"
	curl -fsSL --max-time 180 -o "$tarball" "$url"
	printf '%s  %s\n' "$REGDB_SHA256" "$tarball" | sha256sum -c -
	tar -xJf "$tarball" -C "$TMP" \
	    "wireless-regdb-$REGDB_VERSION/regulatory.db" \
	    "wireless-regdb-$REGDB_VERSION/regulatory.db.p7s"
	cp "$TMP/wireless-regdb-$REGDB_VERSION/regulatory.db" "$DEST/"
	cp "$TMP/wireless-regdb-$REGDB_VERSION/regulatory.db.p7s" "$DEST/"
fi

printf 'stage-firmware: staged %s (%s)\n' "$DEST" \
    "$(du -sh "$DEST" | cut -f1)"

# Record what was staged so two machines can be compared without shipping the
# blobs in the source tree.
(
	cd "$DEST"
	find . -type f ! -name MANIFEST.sha256 -exec sha256sum {} + |
	    LC_ALL=C sort -k2 > MANIFEST.sha256
)
printf 'stage-firmware: wrote %s/MANIFEST.sha256\n' "$DEST"
