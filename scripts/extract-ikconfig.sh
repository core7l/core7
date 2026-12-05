#!/bin/sh
# Extract the IKCONFIG blob embedded in a bzImage.
#
# The kernel stores its .config as gzip data between the IKCFG_ST and IKCFG_ED
# markers in the decompressed vmlinux image.  bzImage itself is a gzip stream,
# so first decompress the payload, then locate the markers.
set -eu

KERNEL=${1:?usage: extract-ikconfig KERNEL}
TMP=$(mktemp -d "${TMPDIR:-/tmp}/core7-ikconfig.XXXXXX")
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

[ -f "$KERNEL" ] || {
	printf 'extract-ikconfig: missing %s\n' "$KERNEL" >&2
	exit 1
}

perl -0777 -ne '
	my $magic = "\x1f\x8b\x08";
	my $pos = 0;
	while (($pos = index($_, $magic, $pos)) >= 0) {
		print "$pos\n";
		$pos += 3;
	}
' "$KERNEL" > "$TMP/offsets"

[ -s "$TMP/offsets" ] || {
	printf 'extract-ikconfig: no gzip payload in %s\n' "$KERNEL" >&2
	exit 1
}

tries=0
while IFS= read -r offset; do
	tries=$((tries + 1))
	[ "$tries" -le 8 ] || break

	tail -c +$((offset + 1)) "$KERNEL" 2>/dev/null | \
		gzip -dc > "$TMP/vmlinux" 2>/dev/null || true
	[ -s "$TMP/vmlinux" ] || continue

	start=$(LC_ALL=C grep -abo 'IKCFG_ST' "$TMP/vmlinux" 2>/dev/null | \
		head -n 1 | cut -d: -f1 || true)
	[ -n "$start" ] || continue

	tail -c +$((start + 9)) "$TMP/vmlinux" 2>/dev/null | \
		gzip -dc > "$TMP/config" 2>/dev/null || true
	[ -s "$TMP/config" ] || continue

	cat "$TMP/config"
	exit 0
done < "$TMP/offsets"

printf 'extract-ikconfig: no embedded config in %s\n' "$KERNEL" >&2
exit 1
