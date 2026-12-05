#!/bin/sh
# Validate a kernel image against the Core7 hardware profile.
#
# When CORE7_KERNEL_CONFIG is unset, the .config is read from the IKCONFIG
# blob embedded in the image.  Kernels built without CONFIG_IKCONFIG require
# an explicit config path.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
KERNEL=${1:-"$OS_ROOT/boot/vmlinuz"}
PROFILE=${CORE7_KERNEL_PROFILE:-"$OS_ROOT/kernel/profiles/x86_64-uefi-generic.fragment"}
CONFIG=${CORE7_KERNEL_CONFIG:-}
CONFIG_SOURCE=
TMP=

cleanup()
{
	[ -n "$TMP" ] && rm -rf "$TMP"
}
trap cleanup EXIT HUP INT TERM

[ -f "$KERNEL" ] || {
	printf 'kernel-profile: missing kernel image: %s\n' "$KERNEL" >&2
	exit 1
}
[ -f "$PROFILE" ] || {
	printf 'kernel-profile: missing profile: %s\n' "$PROFILE" >&2
	exit 1
}

file_output=$(file "$KERNEL")
printf '%s\n' "$file_output" | grep -q 'x86 boot executable.*bzImage' || {
	printf 'kernel-profile: not an x86_64 bzImage: %s\n' "$file_output" >&2
	exit 1
}
strings "$KERNEL" | grep -q 'EFI stub:' || {
	printf 'kernel-profile: EFI stub marker missing from %s\n' "$KERNEL" >&2
	exit 1
}

if [ -z "$CONFIG" ]; then
	TMP=$(mktemp -d "${TMPDIR:-/tmp}/core7-kprofile.XXXXXX")
	if ! "$OS_ROOT/scripts/extract-ikconfig.sh" "$KERNEL" \
	    > "$TMP/config" 2>"$TMP/error"; then
		CONFIG="$OS_ROOT/kernel/configs/x86_64-hardware.config"
		[ -f "$CONFIG" ] || {
			cat "$TMP/error" >&2
			printf 'kernel-profile: set CORE7_KERNEL_CONFIG for a kernel without IKCONFIG\n' >&2
			exit 1
		}
		CONFIG_SOURCE=checked-in
	else
		CONFIG="$TMP/config"
		CONFIG_SOURCE=embedded
	fi
fi

[ -n "$CONFIG_SOURCE" ] || CONFIG_SOURCE=provided

[ -f "$CONFIG" ] || {
	printf 'kernel-profile: config not found: %s\n' "$CONFIG" >&2
	exit 1
}

failed=0
while IFS= read -r requirement; do
	case "$requirement" in
	''|'#'*) continue ;;
	esac
	if grep -qxF "$requirement" "$CONFIG"; then
		continue
	fi
	case "$requirement" in
	CONFIG_*=m)
		# A built-in driver is stronger than a module requirement.
		alt=${requirement%=m}=y
		grep -qxF "$alt" "$CONFIG" && continue
		;;
	CONFIG_*=n)
		alt="# ${requirement%=n} is not set"
		grep -qxF "$alt" "$CONFIG" && continue
		;;
	esac
	printf 'kernel-profile: missing %s in %s\n' "$requirement" "$CONFIG" >&2
	failed=1
done < "$PROFILE"
[ "$failed" -eq 0 ] || exit 1

printf 'kernel-profile: image and %s config satisfy the hardware profile\n' \
	"$CONFIG_SOURCE"
