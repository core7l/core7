# Core7 modutils

Minimal replacements for the parts of `kmod` that Core7 needs.  Both programs
are statically linked against musl and installed in `/sbin`.

- `depmod` scans `/lib/modules/<release>` for `.ko` files, reads the
  `depends=` string from each module's `.modinfo` section and writes a text
  `modules.dep`.
- `modprobe` parses `modules.dep`, loads dependencies first with
  `finit_module(2)` and supports `-a`, `-d`, `-n`, `-q`, `-r` and `-V`.

The initramfs builder stages the storage and HID modules that `/init` loads
before the root pivot.  Everything else lives in the persistent root and is
loaded by `/etc/rc` or on demand.

```sh
make modutils                  # build both programs
make -C src/modutils check     # smoke test
```
