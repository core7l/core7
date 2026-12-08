# Core7 firmware staging

Core7 does not redistribute vendor firmware blobs in the source tree. Before
building a hardware-specific image, place the firmware selected for that
machine under `firmware/staged/`, or point `CORE7_FIRMWARE_DIR` at a separate
licensed firmware directory:

```sh
CORE7_FIRMWARE_DIR=/path/to/firmware make iso
```

The contents are copied to `/lib/firmware` in the persistent ext4 root image.
`scripts/stage-firmware.sh` writes `firmware/staged/MANIFEST.sha256` after a
successful staging run, so two machines can be compared before an image is
published.
The kernel must also contain the corresponding driver, either built in or as a
module loaded by the future hardware manager. Typical examples are:

- `regulatory.db` for cfg80211 regulatory handling;
- `iwlwifi-*.ucode` for Intel Wi-Fi;
- `rtl_nic/` and `rtw88/` firmware for supported Realtek devices;
- vendor GPU firmware where the selected DRM driver requires it.

Do not copy a host's complete `/lib/firmware` directory without checking its
licensing and size. The exact Wi-Fi and GPU set should be selected after
collecting `lspci -nnk`, `lsusb`, and `dmesg` from the target machine.
