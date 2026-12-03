#!/bin/sh
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
KERNEL=${1:-"$OS_ROOT/boot/vmlinuz"}
PROFILE=${CORE7_KERNEL_PROFILE:-"$OS_ROOT/kernel/profiles/x86_64-uefi-generic.fragment"}
CONFIG=${CORE7_KERNEL_CONFIG:-}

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

if [ -n "$CONFIG" ]; then
	[ -f "$CONFIG" ] || {
		printf 'kernel-profile: config not found: %s\n' "$CONFIG" >&2
		exit 1
	}
	failed=0
	while IFS= read -r requirement; do
		case "$requirement" in
		''|'#'*) continue ;;
		esac
		if ! grep -qx "$requirement" "$CONFIG"; then
			printf 'kernel-profile: missing %s in %s\n' "$requirement" "$CONFIG" >&2
			failed=1
		fi
	done < "$PROFILE"
	[ "$failed" -eq 0 ] || exit 1
	printf 'kernel-profile: image and config satisfy generic UEFI profile\n'
else
	printf 'kernel-profile: EFI image OK; config audit skipped (set CORE7_KERNEL_CONFIG)\n'
fi
