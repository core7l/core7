#!/bin/sh
# Boot the current Core7 image in QEMU and assert that userspace reaches rc.
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OS_ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
DISK=${QEMU_DISK:-"$OS_ROOT/build/core7-uefi.img"}
TIMEOUT=${QEMU_SMOKE_TIMEOUT:-45}
LOG=$(mktemp "${TMPDIR:-/tmp}/core7-qemu-smoke.XXXXXX")
trap 'rm -f "$LOG"' EXIT HUP INT TERM

command -v qemu-system-x86_64 >/dev/null 2>&1 || {
	printf 'qemu-smoke: qemu-system-x86_64 is required\n' >&2
	exit 1
}
[ -f "$DISK" ] || {
	printf 'qemu-smoke: missing disk image: %s\n' "$DISK" >&2
	printf 'qemu-smoke: build one with make disk-image\n' >&2
	exit 1
}
command -v timeout >/dev/null 2>&1 || {
	printf 'qemu-smoke: timeout is required\n' >&2
	exit 1
}

status=0
timeout "$TIMEOUT" env QEMU_DISK="$DISK" \
	"$OS_ROOT/scripts/run-qemu.sh" >"$LOG" 2>&1 || status=$?
if [ "$status" -ne 0 ] && [ "$status" -ne 124 ]; then
	cat "$LOG" >&2
	printf 'qemu-smoke: QEMU exited with status %s\n' "$status" >&2
	exit 1
fi

grep -q 'Core7 userspace ready' "$LOG" || {
	cat "$LOG" >&2
	printf 'qemu-smoke: userspace readiness marker not found\n' >&2
	exit 1
}
printf 'qemu-smoke: boot completed successfully\n'
