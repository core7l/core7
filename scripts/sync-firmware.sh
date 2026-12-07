#!/bin/sh
# Stage a curated linux-firmware subset into firmware/staged/ for Core7.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
OUT_DIR=${CORE7_FIRMWARE_DIR:-"$OS_ROOT/firmware/staged"}
SRC_DIR=${CORE7_FIRMWARE_SOURCE:-"/lib/firmware"}

if [ ! -d "$SRC_DIR" ] && [ -d "/usr/lib/firmware" ]; then
	SRC_DIR="/usr/lib/firmware"
fi

[ -d "$SRC_DIR" ] || {
	printf 'sync-firmware: source firmware directory not found (%s)\n' "$SRC_DIR" >&2
	exit 1
}

mkdir -p "$OUT_DIR"

copy_glob() {
	subdir=$1
	pattern=$2
	if [ -n "$subdir" ]; then
		[ -d "$SRC_DIR/$subdir" ] || return 0
		mkdir -p "$OUT_DIR/$subdir"
		for f in "$SRC_DIR/$subdir"/$pattern; do
			[ -e "$f" ] || continue
			cp -a "$f" "$OUT_DIR/$subdir/"
		done
	else
		for f in "$SRC_DIR"/$pattern; do
			[ -e "$f" ] || continue
			cp -a "$f" "$OUT_DIR/"
		done
	fi
}

# Wi-Fi: Intel, Realtek, Qualcomm Atheros, MediaTek
copy_glob "" "iwlwifi-*.ucode*"
copy_glob "" "iwlwifi-*.pnvm*"
copy_glob "rtw88" "*"
copy_glob "ath10k" "*"
copy_glob "ath11k" "*"
copy_glob "mediatek" "mt7921*"
copy_glob "mediatek" "WIFI_*"
copy_glob "mediatek" "BT_RAM_CODE_MT7921*"
copy_glob "mediatek" "mt76*"

# Ethernet NICs: Realtek
copy_glob "rtl_nic" "*"

# GPUs: AMD and Intel
copy_glob "amdgpu" "*"
copy_glob "i915" "*"

# Bluetooth: Intel and Realtek
copy_glob "intel" "ibt-*"
copy_glob "rtl_bt" "*"

# Regulatory database for cfg80211
if [ -f "$SRC_DIR/regulatory.db" ] || [ -f "$SRC_DIR/regulatory.db.zst" ]; then
	copy_glob "" "regulatory.db*"
elif command -v curl >/dev/null 2>&1; then
	curl -fsSL -o "$OUT_DIR/regulatory.db" \
	    "https://git.kernel.org/pub/scm/linux/kernel/git/sforshee/wireless-regdb.git/plain/regulatory.db" || true
	curl -fsSL -o "$OUT_DIR/regulatory.db.p7s" \
	    "https://git.kernel.org/pub/scm/linux/kernel/git/sforshee/wireless-regdb.git/plain/regulatory.db.p7s" || true
fi

printf 'sync-firmware: staged %s in %s\n' "$(du -sh "$OUT_DIR" | cut -f1)" "$OUT_DIR"
