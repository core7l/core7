# Core7 desktop stack

The desktop is built in dependency order. The target C++ runtime comes first,
then libffi and Wayland, followed by GLib, Pango, Cairo, fontconfig, Mesa,
GTK's Wayland backend, a compositor, and finally Firefox.

Build the current layers with:

```sh
CORE7_LLVM_SOURCE=/path/to/llvm-project toolchain/build-runtimes.sh
scripts/build-libffi.sh
scripts/build-pcre2.sh
scripts/build-zlib.sh
scripts/build-glib.sh
scripts/build-wayland.sh
scripts/stage-desktop-runtime.sh
scripts/check-desktop-stack.sh
```

The Wayland script uses the pinned source archive in `dist/` and installs the
target libraries, headers, and pkg-config metadata into the Core7 sysroot.

Verified target layers currently include libc++/libc++abi/libunwind, libffi,
zlib, PCRE2, Wayland 1.26.0, and GLib 2.90.2. The runtime staging path is
implemented and `make desktop-check` verifies a target x86_64 binary against
GLib and Wayland. The remaining desktop work is font/rendering libraries,
GTK's Wayland backend, a compositor, and Firefox.

GTK and Firefox are not considered complete until their target binaries link
against this sysroot and run in a Core7 hardware or QEMU desktop session.
