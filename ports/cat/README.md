# ports/cat

Upstream: OpenBSD 7.6 `bin/cat/cat.c`.

`cat(1)` uses `pledge(2)` and `getprogname(3)`, both provided by
`libbsdcompat.a`.  **No patches are required.**

The source is not tracked; populate it once with:

```sh
scripts/sync-openbsd.sh bin/cat/cat.c
```

Then:

```sh
make -C ports/cat
make -C ports/cat check
make -C ports/cat install DESTDIR=$PWD/rootfs
```

The pledge promises used by the binary are recorded in `pledge`.

## Porting notes

* `pledge` is currently a permissive stub (see `compat/README.md`).
* `cat`'s `raw_cat()` reports `EISDIR` from `read(2)` on directories,
  which matches the expected Linux behaviour.
* `-b`/`-n`/`-s`/`-t`/`-e`/`-v`/`-u` are upstream behaviour and are
  covered by `test.sh`.
