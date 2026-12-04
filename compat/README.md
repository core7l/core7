# core7 BSD compatibility layer

`libbsdcompat.a` supplies the BSD/OpenBSD interfaces that musl 1.2.5 does
not provide.  Ported OpenBSD sources are compiled with this directory's
headers and linked against the static archive; no source patch is needed
for a program that only uses the interfaces listed below.

## Using it

Every ported translation unit is force-included with `bsd_compat.h` and
uses the compat include directory:

```sh
${CORE7_ROOT}/toolchain/scripts/core7-cc \
    -static -O2 -Wall -Wextra \
    -I${CORE7_ROOT}/compat/include \
    -include ${CORE7_ROOT}/compat/include/bsd_compat.h \
    cat.c \
    ${CORE7_ROOT}/build/libbsdcompat.a \
    -o cat
```

`-I` makes `<fts.h>`, `<vis.h>`, `<readpassphrase.h>` and the vendored
`<sys/queue.h>` / `<sys/tree.h>` resolve to this layer.  The archive must
come after the objects that use it.

Build and test the layer on its own:

```sh
make -C compat          # build/libbsdcompat.a
make -C compat check    # compat self-tests
```

## Provided by compat

| Header | Symbols | Source |
| --- | --- | --- |
| `<stdlib.h>` | `strtonum`, `mergesort`, `heapsort`, `recallocarray` | `strtonum.c`, `mergesort.c`, `heapsort.c`, `recallocarray.c` |
| `<stdlib.h>` | `arc4random`, `arc4random_buf`, `arc4random_uniform` | `arc4random.c` |
| `<string.h>` | `strmode`, `timingsafe_bcmp`, `timingsafe_memcmp` | `strmode.c`, `timingsafe_*.c` |
| `<stdio.h>` | `fparseln`, `fpurge`, `funopen` and `FPARSELN_*` | `fparseln.c`, `funopen.c` |
| `<unistd.h>` | `setmode`, `getmode`, `getprogname`, `setprogname`, `pledge`, `unveil`, `setproctitle`, `closefrom` | `setmode.c`, `getprogname.c`, `pledge.c`, `setproctitle.c`, `closefrom.c` |
| `<glob.h>` | `glob`, `globfree` and the BSD `GLOB_*` flags | `glob.c` |
| `<pwd.h>`, `<grp.h>` | `user_from_uid`, `group_from_gid`, `uid_from_user`, `gid_from_group` | `pwcache.c` |
| `<util.h>` | `getbsize` | `getbsize.c` |
| `<fts.h>` | `fts_open`, `fts_close`, `fts_read`, `fts_set`, `fts_children` | `fts.c` |
| `<vis.h>` | `vis`, `strvis`, `strnvis`, `stravis`, `strvisx`, `unvis`, `strunvis`, `strnunvis` | `vis.c`, `unvis.c` |
| `<readpassphrase.h>` | `readpassphrase` | `readpassphrase.c` |
| `<sys/queue.h>`, `<sys/tree.h>` | BSD list/tailq/tree macros | vendored upstream headers |
| `<sys/cdefs.h>` | `__BEGIN_DECLS`, `__dead`, `__unused`, `__packed`, `DEF_WEAK`, ... | `include/sys/cdefs.h` |

`include/bsd_compat.h` also defines the OpenBSD typedefs (`u_char`,
`u_int`, ...), `ALIGN`/`ALIGNBYTES`, `DEFFILEMODE`, `S_ISTXT`, `nitems`,
the `timespec*` helpers and `TCSASOFT`.

## Provided by musl (not redefined)

`strlcpy`, `strlcat`, `reallocarray`, `getentropy`, `explicit_bzero`,
`strsep`, `memmem`, `strcasestr`, `strchrnul`, `qsort_r`, `getopt_long`,
`err`/`errx`/`warn`/`warnx`, `fgetln`, `getline`, `asprintf`, `vasprintf`.

Defining these again would conflict with libc at link time, so the compat
archive deliberately omits them.

## Deliberate stubs and limitations

* `pledge(2)` / `unveil(2)` return success and enforce nothing.
  Seccomp-bpf and mount-namespace enforcement is planned for M9.
* `setproctitle()` only updates the 16-byte Linux `comm` name via
  `prctl(PR_SET_NAME)`; it cannot rewrite `argv[]`.
* `getprogname()` uses `setprogname()` when called, otherwise reads the
  first NUL-terminated field of `/proc/self/cmdline`.
* `getmntinfo()`, `statfs`/`statvfs` flag translation, `chflags(2)` and
  `<sys/file.h>` file flags are **not** provided yet.  Ports that need
  them (for example `ls -o`) must be patched or extended.
* `arc4random()` is implemented directly on `getentropy(2)` instead of
  vendoring the OpenBSD ChaCha state machine.  Linux `getentropy` is
  cheap and fork-safe, so no per-process reseed state is required.
* `<glob.h>` and `glob(3)` come from OpenBSD.  The compat header and
  implementation take precedence over musl's smaller `glob_t`, so programs
  built against this layer see the BSD flags (`GLOB_QUOTE`, `GLOB_BRACE`,
  `GLOB_NOMAGIC`, `GLOB_MAGCHAR`, ...).  Statically linked core7 programs
  are the only consumers of the symbol.
* `funopen(3)` is a small core7 shim over musl's `fopencookie(3)`.
  `fpurge(3)` and `closefrom(3)` are declared here because musl does not
  declare them, even though the archive provides their implementations.
* `sys/tree.h` is the OpenBSD header, but the generated functions need
  `-Wno-null-pointer-arithmetic` on Clang; the compat Makefile sets it.
* Some musl headers (`bits/stat.h`, `mqueue.h`, `sys/msg.h`, `sys/shm.h`,
  `utmpx.h`, `netinet/ip_icmp.h`) use `__unused` as a member name.
  `bsd_compat.h` includes them before defining the `__unused` attribute.

## Vendored upstream code

`fts.c`, `fts.h`, `vis.c`, `vis.h`, `unvis.c`, `queue.h`, `tree.h`,
`glob.c`, `glob.h`, `charclass.h`,
`setmode.c`, `strmode.c`, `strtonum.c`, `getbsize.c`, `pwcache.c`,
`mergesort.c`, `heapsort.c`, `fparseln.c`, `readpassphrase.c`,
`timingsafe_bcmp.c` and `timingsafe_memcmp.c` are OpenBSD/NetBSD sources.
Their copyright and licence headers are preserved verbatim.  Local
changes are limited to Linux/musl portability:

* `d_namlen` replaced with `strlen(d_name)` (Linux `struct dirent` has no
  `d_namlen`).
* `__pledge_open` replaced with `open`, and `VSTATUS` guarded with
  `#ifdef VSTATUS`.
* `#include "util.h"` removed from `fparseln.c`; its flags are declared
  by `bsd_compat.h`.
* The `getpass()` wrapper in `readpassphrase.c` was removed because musl
  already exports `getpass`; keeping it would shadow libc.
* `__unused` / `DEF_WEAK` / `__FBSDID` compatibility comes from
  `include/sys/cdefs.h` rather than editing each file.
* `fts.h`, `vis.h` and `readpassphrase.h` include the musl headers that
  provide `size_t`, `ssize_t` and `struct stat`; OpenBSD gets these from
  its own `<sys/types.h>` included earlier by most programs.

## Tests

`compat/tests/compat_test.c` exercises `strtonum`, the random API,
`strmode`, `recallocarray`, timing-safe comparisons, `fparseln`,
`setmode`/`getmode`, `queue.h`, `tree.h`, `vis`/`unvis`, `fts`, the
sorting functions, `pwcache`, `getbsize` and the syscall stubs.  The
target is statically linked, so `make check` also proves that the archive
is self-contained against the core7 musl sysroot.
