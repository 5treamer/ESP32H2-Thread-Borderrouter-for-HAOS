# Changelog

All changes to firmware, configuration and build, with rationale.
Causes from bug analyses are marked as [confirmed] or [assumption].
Versions correspond to Git tags and GitHub releases.

## [Unreleased]

### Configuration
- Link Metrics (Enhanced-ACK probing) in the RCP: not enabled [confirmed]. With
  `CONFIG_OPENTHREAD_LINK_METRICS=y` the link fails with undefined `otLinkMetricsEnhAckGenData`
  and `otLinkMetricsConfigureEnhAckProbing`: the RCP source list of ESP-IDF v5.5.6
  (`srcs_radio.cmake`) does not contain `examples/platforms/utils/link_metrics.cpp`.
- CSL: no change. The border router is CSL transmitter; scheduling runs on the host and the RCP
  already reports `OT_RADIO_CAPS_TRANSMIT_TIMING`. `CONFIG_OPENTHREAD_CSL_ENABLE` (CSL receiver,
  for a sleeping radio) is not needed.
- Transmit power unchanged: driver default, maximum of the chip's power table on all channels
  (`ieee802154_pib_init`, ESP32-H2: +20 dBm).

### Build
- Two variants: `merged-binary-4MB.bin` (as before) and `merged-binary-2MB.bin` (overlay
  `sdkconfig.defaults.2mb`, only `CONFIG_ESPTOOLPY_FLASHSIZE_2MB=y`). Rationale: 2 MB boards
  (`ESP32-H2FH2`) do not boot a 4 MB image. The partition table fits into 2 MB.
- `scripts/build.sh` takes the flash size as argument, output in `out/<size>/`; checks
  that `CONFIG_OPENTHREAD_DIAG` is not set.
- Workflow: build matrix over both flash sizes; release contains both images.
- Release file names changed: `merged-binary.bin` is now `merged-binary-4MB.bin`.

## [1.0.0] - 2026-11-03

First public version. Tested on hardware (see README).

### Base
- Project copied from `examples/openthread/ot_rcp` of ESP-IDF v5.5.6 (tag commit `880a203a`),
  source code unchanged.
  Rationale: latest bugfix release; newest OpenThread revision (`43cc05a9`) among the checked
  candidates (v5.5.6, v6.0.3, v6.1); Spinel values (protocol 4.3, RCP API 11, minimum host 4)
  identical to OTBR POSIX `v2026.09.0` (stable) and `v2026.10.0` (beta) of the Home Assistant
  add-on 3.3.0.
- Build in container `espressif/idf:v5.5.6`, pinned by digest `sha256:bf72fe7a...`.
  Rationale: reproducible, no local ESP-IDF needed.

### Configuration (deviations from the example)
- `CONFIG_OPENTHREAD_RCP_USB_SERIAL_JTAG=y`. Rationale: the board only has the native USB port.
- `CONFIG_ESP_CONSOLE_UART_DEFAULT=y`, `CONFIG_ESP_CONSOLE_SECONDARY_USB_SERIAL_JTAG=y` set
  explicitly. Rationale: primary console off the USB channel; the secondary USB console is a
  Kconfig dependency of the USB RCP transport.
- `CONFIG_BOOTLOADER_LOG_LEVEL_NONE=y` (example: `ERROR`). Rationale: no text output on the USB
  channel shared with Spinel.
- `CONFIG_ESPTOOLPY_FLASHSIZE_4MB=y`. Rationale: common flash size of ESP32-H2 Supermini boards.
- Not set: `CONFIG_BOOT_ROM_LOG_ALWAYS_OFF`. Rationale: burns an eFuse irreversibly.

### Build
- `scripts/build.sh`: set-target, check of critical sdkconfig options, build, merge-bin,
  SHA256, version info.
- `dependencies.lock` committed: pins `esp-qa/coexist-cmd 0.0.2`, `espressif/iperf-cmd 1.0.3`,
  `espressif/iperf 1.0.3` with hashes. Rationale: without it, registry components were resolved
  anew on every build. The build fails if the lock file changes.
- Workflow: manual trigger, tag `v*` and published releases; artifacts; release assets;
  logs, sdkconfig and versions uploaded also on failure. Actions pinned by commit SHA.
