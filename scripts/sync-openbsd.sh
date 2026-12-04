#!/bin/sh
# sync-openbsd.sh -- populate vendor/openbsd/<version> with upstream files.
#
# Usage:
#   scripts/sync-openbsd.sh [--check] [file ...]
#
# With no file arguments the files needed by the current ports are fetched.
# --check only verifies that they are already present.
#
# The preferred source is the official src.tar.gz, verified against a
# SHA256 file in dist/ when one is available.  Release tarballs for old
# versions are eventually removed from the mirrors; in that case the
# script falls back to the unversioned openbsd/src GitHub mirror and says
# so.  vendor/ and dist/ are intentionally not tracked by git.

set -eu

CORE7_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
VER=${OPENBSD_VER:-7.6}
MIRROR=${OPENBSD_MIRROR:-https://cdn.openbsd.org/pub/OpenBSD}
DIST="$CORE7_ROOT/dist"
VENDOR="$CORE7_ROOT/vendor/openbsd/$VER"
TARBALL="$DIST/src-$VER.tar.gz"
RAW_MIRROR=${OPENBSD_RAW_MIRROR:-https://raw.githubusercontent.com/openbsd/src/master}

# Files required by the ports in this tree.
default_files="bin/cat/cat.c bin/echo/echo.c bin/pwd/pwd.c
bin/rmdir/rmdir.c bin/sync/sync.c
bin/sleep/sleep.c bin/hostname/hostname.c bin/kill/kill.c
bin/ln/ln.c bin/mkdir/mkdir.c
usr.bin/dirname/dirname.c usr.bin/head/head.c
usr.bin/env/env.c usr.bin/printf/printf.c usr.bin/seq/seq.c
usr.bin/tee/tee.c usr.bin/yes/yes.c usr.bin/wc/wc.c
usr.bin/uniq/uniq.c usr.bin/cut/cut.c
usr.bin/basename/basename.c usr.bin/comm/comm.c
usr.bin/fold/fold.c usr.bin/nl/nl.c usr.bin/paste/paste.c
usr.bin/expand/expand.c usr.bin/unexpand/unexpand.c
usr.bin/cmp/cmp.c usr.bin/cmp/extern.h usr.bin/cmp/misc.c
usr.bin/cmp/regular.c usr.bin/cmp/special.c
usr.bin/tr/tr.c usr.bin/tr/extern.h usr.bin/tr/str.c
usr.bin/xargs/xargs.c usr.bin/xargs/pathnames.h
usr.bin/xargs/strnsubst.c
usr.bin/touch/touch.c usr.bin/printenv/printenv.c
usr.bin/renice/renice.c usr.bin/what/what.c usr.bin/locale/locale.c
usr.bin/rev/rev.c usr.bin/cal/cal.c usr.bin/column/column.c
usr.bin/fmt/fmt.c
usr.bin/tty/tty.c usr.bin/mesg/mesg.c
usr.bin/true/true.c usr.bin/false/false.c
bin/csh/alloc.c bin/csh/char.c bin/csh/char.h bin/csh/const.c
bin/csh/csh.c bin/csh/csh.h bin/csh/dir.c bin/csh/dir.h bin/csh/dol.c
bin/csh/error.c bin/csh/exec.c bin/csh/exp.c bin/csh/extern.h
bin/csh/file.c bin/csh/func.c bin/csh/glob.c bin/csh/hist.c
bin/csh/init.c bin/csh/lex.c bin/csh/misc.c bin/csh/parse.c
bin/csh/pathnames.h bin/csh/proc.c bin/csh/proc.h bin/csh/sem.c
bin/csh/set.c bin/csh/str.c bin/csh/time.c
usr.bin/join/join.c usr.bin/jot/jot.c
usr.bin/nice/nice.c usr.bin/nohup/nohup.c"

check=0
if [ "${1:-}" = "--check" ]; then
	check=1
	shift
fi
if [ $# -eq 0 ]; then
	# shellcheck disable=SC2086
	set -- $default_files
fi

if [ "$check" -eq 1 ]; then
	missing=0
	for f in "$@"; do
		if [ ! -f "$VENDOR/$f" ]; then
			echo "missing: vendor/openbsd/$VER/$f" >&2
			missing=1
		fi
	done
	exit "$missing"
fi

mkdir -p "$DIST" "$VENDOR"

fetch_tarball()
{
	if [ -f "$TARBALL" ]; then
		return 0
	fi
	echo "sync: fetching $MIRROR/$VER/src.tar.gz" >&2
	if ! curl -fL --retry 2 -o "$TARBALL.part" \
	    "$MIRROR/$VER/src.tar.gz"; then
		rm -f "$TARBALL.part"
		return 1
	fi
	mv "$TARBALL.part" "$TARBALL"
}

if fetch_tarball; then
	if [ -f "$DIST/SHA256" ]; then
		if ! grep " src-$VER.tar.gz\$" "$DIST/SHA256" |
		    (cd "$DIST" && sha256sum -c -); then
			echo "sync: checksum mismatch for src-$VER.tar.gz" >&2
			exit 1
		fi
	fi
	tar -xzf "$TARBALL" -C "$VENDOR" "$@"
else
	echo "sync: $VER tarball unavailable; using $RAW_MIRROR" >&2
	echo "sync: the mirror tracks -current, not the $VER tag" >&2
	for f in "$@"; do
		mkdir -p "$VENDOR/$(dirname "$f")"
		curl -fL --retry 2 -o "$VENDOR/$f" "$RAW_MIRROR/$f"
	done
fi

for f in "$@"; do
	if [ ! -f "$VENDOR/$f" ]; then
		echo "sync: failed to populate $f" >&2
		exit 1
	fi
done

echo "sync: vendor/openbsd/$VER populated ($*)"
