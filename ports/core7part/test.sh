#!/bin/sh

set -eu

PARTITIONER=${1:?usage: test.sh CORE7PART}
TEST_DIR=$(mktemp -d /tmp/core7part.XXXXXX)
IMAGE=$TEST_DIR/disk.img
trap 'rm -rf "$TEST_DIR"' EXIT HUP INT TERM

truncate -s 8G "$IMAGE"
"$PARTITIONER" --dry-run --create-standard --quiet "$IMAGE" > "$TEST_DIR/out"

grep -q '^CORE7_PART1_SIZE_MB=512$' "$TEST_DIR/out"
grep -q '^CORE7_PART2_SIZE_MB=1$' "$TEST_DIR/out"
grep -q '^CORE7_PART3_SIZE_MB=2048$' "$TEST_DIR/out"
grep -q '^CORE7_PART4_SIZE_MB=' "$TEST_DIR/out"

"$PARTITIONER" --dry-run --create-standard --core7-sys-size fill \
	--quiet "$IMAGE" > "$TEST_DIR/fill"
grep -q '^CORE7_PART3_START=1052672$' "$TEST_DIR/fill"
grep -q '^CORE7_PART3_END=' "$TEST_DIR/fill"
if grep -q '^CORE7_PART4_' "$TEST_DIR/fill"; then
	echo 'core7part: fill layout unexpectedly created a Home partition' >&2
	exit 1
fi

"$PARTITIONER" --show "$IMAGE" > "$TEST_DIR/show" 2>&1
grep -q 'No valid GPT partition table' "$TEST_DIR/show"

"$PARTITIONER" --create-standard --quiet "$IMAGE" > "$TEST_DIR/written"
test "$(dd if="$IMAGE" bs=512 skip=1 count=1 2>/dev/null | dd bs=1 count=8 2>/dev/null)" = "EFI PART"
printf 'core7part: all tests passed\n'
