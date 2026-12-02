# Building the core7 toolchain

Notes for reproducing the `x86_64-linux-musl` sysroot and LLVM wrappers.

## 1. musl sysroot

musl's `configure` assumes a GNU-prefixed cross compiler unless `CC`, `AR`,
and `RANLIB` are set explicitly:

    cd musl-src
    make clean

    CC="clang --target=x86_64-linux-musl" \
    AR=llvm-ar \
    RANLIB=llvm-ranlib \
    CFLAGS="-fuse-ld=lld" \
    ./configure --prefix="$PWD/../toolchain/x86_64-linux-musl"

    make -j"$(nproc)"
    make install

Ignore the non-root failure when `make install` tries to symlink
`/lib/ld-musl-x86_64.so.1` on the host.

## 2. Verify

    scripts/core7-cc -static -O2 -o /tmp/hello /tmp/hello.c
    /tmp/hello
    file /tmp/hello

`./build-toolchain.sh --check` runs this test automatically.

## 3. Optional C++ runtimes (libc++ / libc++abi / libunwind)

    cmake -G Ninja llvm-project/runtimes \
      -DCMAKE_C_COMPILER="$PWD/toolchain/scripts/core7-cc" \
      -DCMAKE_CXX_COMPILER="$PWD/toolchain/scripts/core7-c++" \
      -DCMAKE_C_COMPILER_TARGET=x86_64-linux-musl \
      -DCMAKE_CXX_COMPILER_TARGET=x86_64-linux-musl \
      -DCMAKE_SYSROOT="$PWD/toolchain/x86_64-linux-musl" \
      -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
      -DLLVM_ENABLE_RUNTIMES="libcxx;libcxxabi;libunwind" \
      -DLIBCXXABI_USE_LLVM_UNWINDER=ON \
      -DLIBCXX_HAS_MUSL_LIBC=ON \
      -DLIBCXX_USE_COMPILER_RT=ON \
      -DLIBCXXABI_USE_COMPILER_RT=ON \
      -DLIBUNWIND_USE_COMPILER_RT=ON \
      -DCMAKE_INSTALL_PREFIX="$PWD/toolchain/x86_64-linux-musl" \
      -DCMAKE_BUILD_TYPE=Release

    ninja cxx cxxabi unwind
    ninja install-cxx install-cxxabi install-unwind
