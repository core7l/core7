# core7 ports

Upstream OpenBSD programs built against `compat/` and the core7 static
musl toolchain.  Port sources are not tracked; fetch them with:

```sh
scripts/sync-openbsd.sh
```

Build, test and install a port:

```sh
make -C ports/cat
make -C ports/cat check
make -C ports/cat install DESTDIR=$PWD/rootfs
```

`make ports` builds every port, and `make check` runs the port tests
whose sources have been synced.

The tree currently contains 54 ports. `ksh` is built from the pinned upstream
oksh 7.9 source and is installed as both `/bin/ksh` and `/bin/sh`:

```sh
scripts/sync-oksh.sh
make -C ports/ksh check
```

`fastfetch` is built from pinned upstream 2.71.0 with the desktop detection
libraries disabled. It installs `/usr/bin/fastfetch` and the Core7 text-logo
config under `/root/.config/fastfetch` and `/etc/skel`.

`toybox` and `openbsd-installer` are base-image components; the cpm repository
builder skips them because the multicall binary and the upstream ramdisk layout
are not regular-file package trees.

`openbsd-installer` is the upstream OpenBSD ramdisk installer source, pinned by
commit and checksum. It installs `install`, `upgrade`, `autoinstall`, the
amd64 `install.md`, and the official ramdisk profile into the initramfs. It is
boot-only and intentionally excluded from `.cpm` archives because cpm preserves
regular files only while the upstream ramdisk layout requires symlinks.

## Ports

| Port | Upstream | Patches | Notes |
| --- | --- | --- | --- |
| `cat` | `bin/cat` | none | `pledge`, `getprogname` |
| `basename` | `usr.bin/basename` | none | `pledge` |
| `comm` | `usr.bin/comm` | none | `pledge` |
| `cmp` | `usr.bin/cmp` | none | multi-source |
| `cut` | `usr.bin/cut` | none | `pledge`, `strtonum` |
| `cal` | `usr.bin/cal` | none | standalone |
| `column` | `usr.bin/column` | none | standalone |
| `dirname` | `usr.bin/dirname` | none | `pledge` |
| `echo` | `bin/echo` | none | `pledge` |
| `env` | `usr.bin/env` | none | `pledge` |
| `expand` | `usr.bin/expand` | none | `pledge` |
| `fold` | `usr.bin/fold` | none | `pledge` |
| `fmt` | `usr.bin/fmt` | none | standalone |
| `true` | `usr.bin/true` | none | standalone |
| `false` | `usr.bin/false` | none | standalone |
| `head` | `usr.bin/head` | none | `pledge`, `strtonum` |
| `hostname` | `bin/hostname` | none | standalone |
| `join` | `usr.bin/join` | none | `pledge` |
| `jot` | `usr.bin/jot` | none | `strtonum`, `arc4random` |
| `kill` | `bin/kill` | none | `pledge`, `strtonum` |
| `ln` | `bin/ln` | none | `pledge` |
| `mkdir` | `bin/mkdir` | none | `pledge`, `setmode` |
| `nice` | `usr.bin/nice` | none | `pledge` |
| `nl` | `usr.bin/nl` | none | `pledge` |
| `nohup` | `usr.bin/nohup` | none | `pledge` |
| `paste` | `usr.bin/paste` | none | `pledge` |
| `pwd` | `bin/pwd` | none | `pledge` |
| `printf` | `usr.bin/printf` | none | `pledge` |
| `rmdir` | `bin/rmdir` | none | `pledge` |
| `seq` | `usr.bin/seq` | none | `pledge`, `libm` |
| `sleep` | `bin/sleep` | none | standalone |
| `sync` | `bin/sync` | none | standalone |
| `tee` | `usr.bin/tee` | none | `pledge` |
| `tty` | `usr.bin/tty` | none | `unveil` stub |
| `touch` | `usr.bin/touch` | none | `pledge` |
| `tr` | `usr.bin/tr` | none | multi-source |
| `uniq` | `usr.bin/uniq` | none | `pledge`, `strtonum` |
| `unexpand` | `usr.bin/unexpand` | none | `pledge` |
| `wc` | `usr.bin/wc` | none | `pledge`, `getbsize` |
| `what` | `usr.bin/what` | none | standalone |
| `yes` | `usr.bin/yes` | none | `pledge` |
| `xargs` | `usr.bin/xargs` | none | multi-source |
| `printenv` | `usr.bin/printenv` | none | standalone |
| `renice` | `usr.bin/renice` | none | standalone |
| `rev` | `usr.bin/rev` | none | standalone |
| `locale` | `usr.bin/locale` | none | standalone |
| `mesg` | `usr.bin/mesg` | none | `unveil` stub |
| `ksh` | oksh 7.9 | none | upstream OpenBSD ksh; `/bin/sh` and `/bin/ksh` |
| `csh` | `bin/csh` | none | upstream C shell; generated `const.h`/`error.h`, BSD `glob(3)` |
| `openbsd-installer` | `distrib/miniroot` | none | upstream `install.sub`, amd64 `install.md`, and `dot.profile` |
| `fastfetch` | fastfetch 2.71.0 | none | static musl build; text-logo config in `files/` |
| `core7part` | nux9 installer subsystem | Core7 naming | GPT/ESP/BIOS layout; `--core7-sys-size fill` uses the whole remainder |
