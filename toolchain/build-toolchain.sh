#!/bin/sh
# core7 toolchain helper.
set -eu

prog=${0##*/}
die() { printf '%s: %s\n' "$prog" "$*" >&2; exit 1; }
say() { printf '%s\n' "$*"; }

self=$0
while [ -L "$self" ]; do
	link=$(readlink -- "$self")
	case $link in
	/*) self=$link ;;
	*) self=$(dirname -- "$self")/$link ;;
	esac
done
scripts_dir=$(cd -- "$(dirname -- "$self")/scripts" && pwd) || die "cannot locate scripts/ next to $self"
root=$(cd -- "$scripts_dir/.." && pwd)

usage() {
	cat <<EOF
Usage: $prog [options]

  --check                 verify toolchain + sysroot; compile/link/run hello-world
  --install-wrappers DIR  install core7-* wrappers into DIR/bin
  --seed FILE|URL         extract a toolchain tarball into $root
  --print-config          print resolved paths and host tool locations
  -h, --help              show this help
EOF
}

find_tool() {
	_override=$1
	_name=$2
	if [ -n "$_override" ]; then
		[ -x "$_override" ] || die "not executable: $_override"
		printf '%s\n' "$_override"
		return
	fi
	if [ -x "$root/bin/$_name" ]; then
		printf '%s\n' "$root/bin/$_name"
		return
	fi
	_c=$(command -v "$_name" 2>/dev/null || true)
	[ -n "$_c" ] || return 1
	printf '%s\n' "$_c"
}

sysroot() {
	[ -n "${CORE7_SYSROOT:-}" ] && { printf '%s\n' "$CORE7_SYSROOT"; return; }
	for _c in "$root/x86_64-linux-musl" "$root/sysroot/x86_64-linux-musl"; do
		[ -d "$_c" ] && { printf '%s\n' "$_c"; return; }
	done
	printf '%s\n' "$root/x86_64-linux-musl"
}

print_config() {
	say "repository root : $root"
	say "wrapper scripts : $scripts_dir"
	say "sysroot         : $(sysroot)"
	for t in clang clang++ ld.lld llvm-ar llvm-ranlib llvm-nm llvm-strip; do
		if p=$(find_tool "" "$t"); then
			say "  $t -> $p"
		else
			say "  $t -> MISSING"
		fi
	done
}

check() {
	cc=$(find_tool "${CORE7_CLANG:-}" clang) || die "clang not found (set CORE7_CLANG or install LLVM)"
	find_tool "${CORE7_CLANGXX:-}" clang++ >/dev/null || die "clang++ not found (set CORE7_CLANGXX)"
	ld=$(find_tool "" ld.lld) || die "ld.lld not found"
	sr=$(sysroot)
	[ -d "$sr" ] || die "musl sysroot not found at $sr (set CORE7_SYSROOT or run --seed)"

	say "== versions =="
	"$cc" --version | sed -n '1,2p'
	"$ld" --version | sed -n '1p'

	work=$(mktemp -d "${TMPDIR:-/tmp}/core7-tc-check.XXXXXX")
	trap 'rm -rf "$work"' EXIT INT TERM

	say "== C hello-world =="
	cat >"$work/hello.c" <<'EOF'
#include <stdio.h>
int main(void) { printf("core7 toolchain OK (C)\n"); return 0; }
EOF
	"$scripts_dir/core7-cc" -static -O2 -o "$work/hello-c" "$work/hello.c"
	"$work/hello-c"

	if ls "$sr"/lib/libc++* >/dev/null 2>&1 || ls "$sr"/usr/lib/libc++* >/dev/null 2>&1; then
		say "== C++ hello-world =="
		cat >"$work/hello.cc" <<'EOF'
#include <iostream>
int main() { std::cout << "core7 toolchain OK (C++)" << std::endl; return 0; }
EOF
		"$scripts_dir/core7-c++" -static -O2 -o "$work/hello-cxx" "$work/hello.cc"
		"$work/hello-cxx"
	else
		say "== C++ hello-world: skipped (libc++ not present in $sr) =="
	fi

	say "== link check =="
	file "$work/hello-c" 2>/dev/null || true

	say "toolchain check: OK"
}

install_wrappers() {
	dest=$1
	[ -n "$dest" ] || die "--install-wrappers needs a directory"
	mkdir -p "$dest/bin"
	for w in core7-cc core7-c++ core7-ar core7-ranlib core7-nm core7-strip; do
		install -m 0755 "$scripts_dir/$w" "$dest/bin/$w"
	done
	say "installed wrappers into $dest/bin"
}

seed() {
	src=$1
	[ -n "$src" ] || die "--seed needs a file or URL"
	tmp=
	case $src in
	http://*|https://*)
		tmp=$(mktemp "${TMPDIR:-/tmp}/core7-seed.XXXXXX.tar.gz")
		trap 'rm -f "$tmp"' EXIT INT TERM
		say "downloading $src"
		if command -v curl >/dev/null 2>&1; then
			curl -fL --proto '=https' --tlsv1.2 -o "$tmp" "$src"
		elif command -v wget >/dev/null 2>&1; then
			wget -O "$tmp" "$src"
		else
			die "need curl or wget to download a seed"
		fi
		src=$tmp
		;;
	esac
	[ -f "$src" ] || die "no such file: $src"
	say "extracting $src into $root"
	tar -C "$root" -xzf "$src"
	say "seeded toolchain; run '$prog --check' next"
}

action=check
while [ $# -gt 0 ]; do
	case $1 in
	--check) action=check ;;
	--install-wrappers) shift; action_install=${1:-} ;;
	--seed) shift; action_seed=${1:-} ;;
	--print-config) action=print ;;
	-h|--help) usage; exit 0 ;;
	*) die "unknown option: $1 (try --help)" ;;
	esac
	shift
done

if [ -n "${action_install:-}" ]; then
	install_wrappers "$action_install"
elif [ -n "${action_seed:-}" ]; then
	seed "$action_seed"
else
	case $action in
	print) print_config ;;
	check) check ;;
	esac
fi
