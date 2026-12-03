core7 toolchain
===============

Clang, LLD, LLVM binutils, and a musl sysroot targeting `x86_64-linux-musl`.
No GCC, GNU binutils, or glibc on the target side.

Wrappers
--------

Use the relocatable wrappers in `scripts/` instead of bare `clang`:

    core7-cc      clang --target=x86_64-linux-musl --sysroot=... -fuse-ld=lld \
                        -rtlib=compiler-rt -unwindlib=none
    core7-c++     clang++ with -stdlib=libc++ and target libc++ headers/libs
    core7-ar      llvm-ar
    core7-ranlib  llvm-ranlib
    core7-nm      llvm-nm
    core7-strip   llvm-strip

`-rtlib=compiler-rt -unwindlib=none` is required on every link because the
musl sysroot provides no GCC crt objects or libgcc.

Source `scripts/env.sh` to set `PATH`, `CC`, `CXX`, `AR`, `RANLIB`, `NM`, and
`STRIP`:

    . /path/to/toolchain/scripts/env.sh

Verify
------

    ./build-toolchain.sh --check
    ./build-toolchain.sh --print-config

See BUILD.md for how the musl sysroot is built from source.
