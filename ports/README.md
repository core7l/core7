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
| `echo` | `bin/echo` | none | `pledge` |
| `true` | `usr.bin/true` | none | standalone |
| `false` | `usr.bin/false` | none | standalone |
| `pwd` | `bin/pwd` | none | `pledge` |
| `rmdir` | `bin/rmdir` | none | `pledge` |
| `sleep` | `bin/sleep` | none | standalone |
| `sync` | `bin/sync` | none | standalone |
