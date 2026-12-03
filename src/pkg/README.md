# cpm

`cpm` is Core7's small native package manager. Version 0.1 uses a
little-endian `CPM1PKG` binary format and installs regular files without
spawning `tar`, `gzip` or a helper process. Packages are sorted while they are
created, so the same port produces deterministic file order.

## Commands

```sh
make cpm
make -C src/pkg check

build/host/cpm pack NAME VERSION STAGE OUTPUT.cpm
build/host/cpm --root ROOT install OUTPUT.cpm
build/host/cpm --root ROOT list
build/host/cpm --root ROOT verify NAME
build/host/cpm --root ROOT remove NAME

make packages          # build all port packages
make install-packages  # install those packages into rootfs through cpm
```

## Storage layout

The target filesystem keeps different kinds of state separate. V0.1 accepts
explicit local archive paths; the cache and repository paths below define the
layout for the repository-fetch command that comes next:

| Path | Purpose | Reason |
| --- | --- | --- |
| `/var/cache/cpm/packages` | downloaded `.cpm` archives | disposable cache; safe to clear |
| `/var/db/cpm/installed` | one manifest per installed package | authoritative ownership and verification state |
| `/etc/cpm/repositories` | repository locations | configuration, not package payload |
| `/var/lib/cpm/repo` | optional offline/local repository | durable package source when the image carries one |

The build tree uses `dist/cpm/repo`; `dist/` is ignored and is therefore not
part of the source repository. The current repository builder emits an
`INDEX` file and one archive for each of the 43 currently buildable ports.

`/var/cache` is intentionally not the source of truth: it can be removed to
reclaim space. `/var/db/cpm` is the small persistent database, represented as
line-oriented manifests so recovery and debugging do not require SQLite.

## Scope

The first format accepts regular files only, rejects unsafe paths and refuses
to overwrite files already present or owned by another package. It records a
fast FNV-1a 64-bit content checksum for verification. Signed indexes,
dependencies, symlinks and cryptographic hashes belong to the next format
revision; they should be added with compatibility tests rather than silently
changing `CPM1PKG`.

The package manager is intentionally self-contained under `src/pkg`, so it can
be split into a separate `core7-cpm` repository once the format and repository
protocol settle. Until then, keeping the source in Core7 makes cross-toolchain,
rootfs and port integration tests atomic.
