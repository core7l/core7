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

## Ports

| Port | Upstream | Patches | Notes |
| --- | --- | --- | --- |
| `cat` | `bin/cat` | none | `pledge`, `getprogname` |
| `cut` | `usr.bin/cut` | none | `pledge`, `strtonum` |
| `dirname` | `usr.bin/dirname` | none | `pledge` |
| `echo` | `bin/echo` | none | `pledge` |
| `env` | `usr.bin/env` | none | `pledge` |
| `true` | `usr.bin/true` | none | standalone |
| `false` | `usr.bin/false` | none | standalone |
| `head` | `usr.bin/head` | none | `pledge`, `strtonum` |
| `hostname` | `bin/hostname` | none | standalone |
| `kill` | `bin/kill` | none | `pledge`, `strtonum` |
| `ln` | `bin/ln` | none | `pledge` |
| `mkdir` | `bin/mkdir` | none | `pledge`, `setmode` |
| `pwd` | `bin/pwd` | none | `pledge` |
| `printf` | `usr.bin/printf` | none | `pledge` |
| `rmdir` | `bin/rmdir` | none | `pledge` |
| `seq` | `usr.bin/seq` | none | `pledge`, `libm` |
| `sleep` | `bin/sleep` | none | standalone |
| `sync` | `bin/sync` | none | standalone |
| `tee` | `usr.bin/tee` | none | `pledge` |
| `uniq` | `usr.bin/uniq` | none | `pledge`, `strtonum` |
| `wc` | `usr.bin/wc` | none | `pledge`, `getbsize` |
| `yes` | `usr.bin/yes` | none | `pledge` |
