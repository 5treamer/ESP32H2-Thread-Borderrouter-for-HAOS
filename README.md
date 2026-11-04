# ESP32-H2 OpenThread RCP over USB for Home Assistant

Firmware that runs an ESP32-H2 board with only the native USB port (USB-Serial-JTAG, no
USB-UART bridge), such as the "ESP32-H2 Supermini", as an OpenThread Radio Co-Processor (RCP).
The board is plugged into the Home Assistant host and used by the
"OpenThread Border Router" add-on as Thread radio, e.g. for Matter-over-Thread devices.

This setup is not officially supported by Home Assistant or Espressif. The firmware is the
unmodified ESP-IDF example `ot_rcp`; only the configuration is changed.

Tested with: ESP32-H2 Supermini (4 MB flash, chip revision v0.1), Raspberry Pi 4,
Home Assistant OS 18.4, Core 2026.10.4, OpenThread Border Router add-on 3.3.0.
Result: RCP detected, Thread network formed, Matter-over-Thread devices paired and controlled.

Contents:
[Download](#download) |
[Flash size](#flash-size) |
[Flashing](#flashing) |
[Home Assistant setup](#home-assistant-setup) |
[Troubleshooting](#troubleshooting) |
[Bug reports](#bug-reports) |
[Technical details](#technical-details) |
[Build and release](#build-and-release) |
[License](#license)

## Download

Download from the [latest release](../../releases/latest):

- `merged-binary-4MB.bin`: single merged image (bootloader, partition table, application) for
  boards with 4 MB flash or more, flash at `0x0`
- `merged-binary-2MB.bin`: the same for boards with 2 MB flash (see [Flash size](#flash-size))
- `*.sha256`: checksums
- `versions.txt`, `sdkconfig-4MB`, `sdkconfig-2MB`: build information

Verify the checksum in the download folder (example for the 4 MB image):

```bash
sha256sum -c merged-binary-4MB.bin.sha256
```

On macOS use `shasum -a 256 -c merged-binary-4MB.bin.sha256`. Expected output:
`merged-binary-4MB.bin: OK`.

## Flash size

Two images are built that differ only in the flash size in the image header:
`merged-binary-4MB.bin` (`CONFIG_ESPTOOLPY_FLASHSIZE_4MB=y`) and `merged-binary-2MB.bin`
(`CONFIG_ESPTOOLPY_FLASHSIZE_2MB=y`, overlay `sdkconfig.defaults.2mb`). Firmware, features and
partition table are identical; the partition table (application ends at `0x110000`) fits into
2 MB. Boards are sold with different flash sizes, so check yours:

- After connecting in esptool-js (see below), the output shows `Flash ID: xxxxxx`. The first two
  hex digits encode the size: `15` = 2 MB, `16` = 4 MB, `17` = 8 MB. Example: `1640c8` = 4 MB.
- Alternatively the chip marking: `ESP32-H2FH2` = 2 MB, `ESP32-H2FH4` = 4 MB embedded flash.

A 4 MB image does not boot on a 2 MB chip (ESP-IDF aborts with
`Detected size(2048k) smaller than the size in the binary image header(4096k)`; this message
is not visible because the console is not on USB). Use `merged-binary-2MB.bin` for 2 MB boards
and `merged-binary-4MB.bin` for 4 MB boards. Larger flash (8 MB and more) works with the
4 MB image.

## Flashing

Flashing works from any desktop browser with Web Serial support (Chrome, Edge and other
Chromium-based browsers) on Windows, macOS, Linux or ChromeOS. The steps below use
[esptool-js](https://espressif.github.io/esptool-js/), the browser version of Espressif's
`esptool`, because the chip is made by Espressif. Other Web Serial flashers may work but were
not tested.

Requirement: a USB data cable (charge-only cables do not work).

1. Enter download mode: connect the board, hold BOOT, press and release RESET, release BOOT.
   This is often not necessary, because the USB-Serial-JTAG port is always present in hardware
   and esptool-js can reset the chip through it.
2. Check that the operating system shows a serial port:
   macOS `/dev/cu.usbmodem*`, Linux `/dev/ttyACM*`, Windows `COMx` (Device Manager).
   USB IDs: vendor `0x303a`, product `0x1001`.
3. Open <https://espressif.github.io/esptool-js/>, click Connect, select the port.
   The output should show `Chip is ESP32-H2`. Note the `Flash ID` (see [Flash size](#flash-size)).
4. Optional for previously used boards: Erase Flash.
5. Program: Flash Address `0x0`, file `merged-binary-4MB.bin` (or `merged-binary-2MB.bin`, see
   [Flash size](#flash-size)). Leave Flash Mode, Flash Frequency
   and Flash Size at `keep`. Click Program. The log ends with `Hash of data verified`.
6. Unplug and replug the board (or press RESET).

After flashing, the firmware sends nothing readable on USB. This is intended (see
[Logging](#logging)).

## Home Assistant setup

Menu names refer to the English UI and may differ between versions. Newer Home Assistant
versions call add-ons "apps".

1. Connect the board to the host, preferably through a short USB extension cable on a USB 2.0 port.
2. Settings > System > Hardware > (three dots) All hardware: an entry
   `/dev/serial/by-id/usb-Espressif_USB_JTAG_serial_debug_unit_<MAC>-if00` must be present.
3. Install the add-on "OpenThread Border Router" from the add-on store. Do not start it yet.
4. Configuration:

   | Option | Value | Note |
   |---|---|---|
   | device | `/dev/serial/by-id/usb-Espressif_USB_JTAG...` | not `/dev/ttyAMA*` (Raspberry Pi UART) |
   | baudrate | `460800` | not used as line rate by USB CDC |
   | flow_control | off | add-on default is on; USB-Serial-JTAG has no RTS/CTS |

5. Start the add-on, enable "Start on boot" and "Watchdog".
6. Check the add-on log: `Role detached -> leader` means the Thread network is up.
7. Settings > Devices & services: the integrations "Open Thread Border Router" and "Thread" are
   discovered automatically. In Thread > Configure, set the network as preferred network.
8. Install the "Matter Server" add-on and add the Matter integration.
9. In the Home Assistant companion app, sync the Thread credentials
   (Settings > Companion app > Troubleshooting/Debugging).
10. Pair devices in the companion app: Settings > Devices & services > Add device >
    Add Matter device, scan the Matter QR code.

## Troubleshooting

| Symptom | Cause / action |
|---|---|
| Add-on log: `hdlc_interface ... No such file or directory` | Wrong or missing device path. Select the exact `/dev/serial/by-id/usb-Espressif_USB_JTAG...` entry. Check cable and port. |
| Add-on hangs or restarts after a USB disconnect | An RCP over USB does not always recover from disconnects. Restart the add-on; if that does not help, replug the board and restart the add-on. |
| Add-on log: `radio tx timeout`, `RCP failure detected`, `RCP recovery is done` | The RCP did not confirm a transmission in time; the host reset it successfully. Occasional occurrences are harmless. Likely cause: a busy 2.4 GHz band (neighbouring Wi-Fi). If frequent, move the Thread channel into a gap between Wi-Fi channels 1, 6 and 11 (Thread 15, 20 or 25). |
| Poor range, devices drop out | USB 3.0 ports and cables emit noise in the 2.4 GHz band. Use a short USB extension and a USB 2.0 port, away from the host and SSDs. |
| Pairing fails, devices unreachable | Thread and Matter require working IPv6, multicast and mDNS. Ethernet is more reliable than Wi-Fi for the host. Keep IPv6 enabled. Phone and host must be on the same network. |
| `Failed to send ... error:NoAck` to a battery device | Sleepy end devices are often not awake. Matter retries automatically. |
| No serial port on the computer | Charge-only cable, USB hub, or download mode not entered. |

### Logging

USB-Serial-JTAG is the only channel between host and radio and carries the binary Spinel/HDLC
protocol. Any text output on it would corrupt the protocol. Therefore:

- application log: `CONFIG_LOG_DEFAULT_LEVEL_NONE=y`, OpenThread log: `CONFIG_OPENTHREAD_LOG_LEVEL_NONE=y`
- bootloader log: `CONFIG_BOOTLOADER_LOG_LEVEL_NONE=y`
- panic: `CONFIG_ESP_SYSTEM_PANIC_SILENT_REBOOT=y`
- primary console on UART0, no OpenThread CLI or console

Errors are only visible in the log of the OpenThread Border Router add-on.

ESP-IDF requires the secondary console on USB-Serial-JTAG for the USB RCP transport
(`depends on ESP_CONSOLE_SECONDARY_USB_SERIAL_JTAG`), so it stays enabled but receives no output.
The short ROM boot message cannot be disabled without burning an eFuse (not done here). In the
test setup it did not disturb the protocol.

## Bug reports

Open an issue with the "Bug report" template. Required: Home Assistant version, add-on version,
add-on configuration (device, baudrate, flow control), full add-on log from start, optionally
hardware info.

Issues are public. Before posting, remove:

- the network key, PSKc and "Active dataset TLVs" (contain the Thread network key)
- the serial number in the device path (`usb-Espressif_USB_JTAG_serial_debug_unit_<MAC>-if00`
  contains the board's MAC address)
- IP addresses, host names, network names and other information you do not want to publish

See also [logs/README.md](logs/README.md).

## Technical details

### Existing firmware

No maintained release of a prebuilt ESP32-H2 RCP image with USB-Serial-JTAG transport and
traceable source, version and checksum was found (as of 2026-11). ESP-IDF contains the CI
configuration `sdkconfig.ci.rcp_usb` (`CONFIG_OPENTHREAD_RCP_USB_SERIAL_JTAG=y`) for the `ot_rcp`
example (copy in `upstream/`), but no binaries. This project therefore builds from the official
example.

### Version selection: ESP-IDF v5.5.6

| Item | Value |
|---|---|
| ESP-IDF | v5.5.6 (tag commit `880a203ae603d08a94d06aa01e0d6761958e5e9e`) |
| Docker image | `espressif/idf:v5.5.6@sha256:bf72fe7a15c22849a9a94147301165a545fb8905d97c176cf748e3e4614cac84` |
| OpenThread (submodule `espressif/openthread`) | `43cc05a9bcf780bd758bad53d897e2d88cf8cb75` (2026-07-21) |
| Spinel in RCP | protocol 4.3, `SPINEL_RCP_API_VERSION 11`, `SPINEL_MIN_HOST_SUPPORTED_RCP_API_VERSION 4` |

Host side, OpenThread Border Router add-on 3.3.0
(`home-assistant/addons`, folder `openthread_border_router`):

| Item | Value |
|---|---|
| OTBR POSIX stable | tag `v2026.09.0`, OpenThread `2a8b4a57` |
| OTBR POSIX beta | tag `v2026.10.0`, OpenThread `cb18e0f5` |
| Spinel in host | protocol 4.3, `SPINEL_RCP_API_VERSION 11`, `SPINEL_MIN_HOST_SUPPORTED_RCP_API_VERSION 4` |

The host rejects an RCP only if its RCP API version is below the host's minimum, or if the RCP
requires a newer host. Both sides use 11/4, so they are compatible at protocol level. ESP-IDF
v6.0.3 and v6.1 were also checked: they use an older OpenThread revision (`b678a4f6`,
2026-07-03) with identical Spinel values. v5.5.6 is the latest bugfix release of a mature
branch and has the newest OpenThread revision of the candidates.

### Configuration

`sdkconfig.defaults` is based on the example's original (`upstream/sdkconfig.defaults.orig`).
Deviations:

| Option | Value | Kconfig location (IDF v5.5.6) |
|---|---|---|
| `CONFIG_IDF_TARGET` | `"esp32h2"` | |
| `CONFIG_OPENTHREAD_RCP_USB_SERIAL_JTAG` | `y` | `components/openthread/Kconfig` |
| `CONFIG_ESP_CONSOLE_UART_DEFAULT` | `y` (UART0) | `components/esp_system/Kconfig` |
| `CONFIG_ESP_CONSOLE_SECONDARY_USB_SERIAL_JTAG` | `y` (required dependency) | `components/esp_system/Kconfig` |
| `CONFIG_BOOTLOADER_LOG_LEVEL_NONE` | `y` (original: ERROR) | `components/bootloader/Kconfig.log` |
| `CONFIG_ESPTOOLPY_FLASHSIZE_4MB` / `_2MB` | `y` (per variant, 2 MB via `sdkconfig.defaults.2mb`) | `components/esptool_py/Kconfig.projbuild` |
| `CONFIG_OPENTHREAD_LINK_METRICS` | `y` (original: not set) | `components/openthread/Kconfig` |

`scripts/build.sh` checks after `set-target` that these options are present in the generated
`sdkconfig`, because Kconfig drops options with unmet dependencies without error. It also fails
if `CONFIG_OPENTHREAD_DIAG` (factory/RF test mode) is enabled.

### Thread 1.2 features: CSL and Link Metrics

- Link Metrics: `CONFIG_OPENTHREAD_LINK_METRICS=y` enables the Link Metrics subject in the RCP
  (`OPENTHREAD_CONFIG_MLE_LINK_METRICS_SUBJECT_ENABLE`). When the host configures
  Enhanced-ACK based probing for a neighbour, the radio adds the Link Metrics IE (LQI, link
  margin, RSSI) to its Enhanced ACKs. MLE-based Link Metrics queries are handled by the host.
- CSL (Coordinated Sampled Listening): a border router acts as CSL transmitter for synchronized
  sleepy end devices (SSED). CSL scheduling runs on the host; the RCP only has to send frames at
  a given time, which it already reports (`OT_RADIO_CAPS_TRANSMIT_TIMING` in
  `esp_openthread_radio.c`). `CONFIG_OPENTHREAD_CSL_ENABLE` only enables the CSL receiver role
  (the radio itself sleeping) and is therefore not set.

Both features are used only if the host (OTBR add-on) and the end devices use them.

### Repository layout

| Path | Content |
|---|---|
| `CMakeLists.txt`, `main/`, `partitions.csv` | unmodified copy of `examples/openthread/ot_rcp` (ESP-IDF v5.5.6) |
| `sdkconfig.defaults` | project configuration (4 MB variant) |
| `sdkconfig.defaults.2mb` | overlay for the 2 MB variant (flash size only) |
| `dependencies.lock` | pinned component versions and hashes |
| `scripts/build.sh` | build, configuration check, merge-bin, checksum, version info |
| `.github/workflows/build.yml` | CI build and release |
| `upstream/` | unmodified reference files from the example |
| `logs/` | instructions for log submissions |

`main/idf_component.yml` references components via `${IDF_PATH}` and `esp-qa/coexist-cmd` from
the Espressif Component Registry (plus `espressif/iperf-cmd` and `espressif/iperf` via
`ot_examples_common`). They are pinned with version and hash in `dependencies.lock`; the build
fails if the lock file changes. These components are not used in this configuration but are
built because of the example manifest.

## Build and release

The workflow `.github/workflows/build.yml` runs in the container `espressif/idf:v5.5.6`
(pinned by digest). No local ESP-IDF installation is needed.

- Triggers: manual (Actions > Build ESP32-H2 OpenThread RCP > Run workflow), push of a tag `v*`,
  or a release published in the GitHub UI.
- Matrix: one job per flash size (`4MB`, `2MB`), each running `scripts/build.sh <size>`.
  Locally (inside the container): `./scripts/build.sh 4MB` or `./scripts/build.sh 2MB`,
  output in `out/<size>/`.
- Steps: `idf.py -D SDKCONFIG_DEFAULTS=... set-target esp32h2`, configuration check,
  `idf.py build`, `idf.py merge-bin -o merged-binary-<size>.bin`, SHA256.
- Artifacts: `firmware-<size>` (image and checksum) and, also on failure, `build-logs-<size>`
  (`build.log`, `sdkconfig`, `versions.txt`, `flasher_args.json`, `dependencies.lock`).
- Release: for a tag `v*` the workflow creates the release or attaches the files to an
  existing one (`merged-binary-4MB.bin`, `merged-binary-2MB.bin`, `.sha256` files,
  `versions.txt`, `sdkconfig-4MB`, `sdkconfig-2MB`).

Create a release either in the GitHub UI (Releases > Draft a new release > choose a new tag such
as `v1.0.1` > Publish release; the files are attached a few minutes later) or by pushing a tag:

```bash
git tag v1.0.1
git push origin v1.0.1
```

## License

Files of this project (configuration, scripts, workflow, documentation) are licensed under the
[PolyForm Noncommercial License 1.0.0](LICENSE.md): free use, modification and distribution for
any noncommercial purpose.

Third-party code keeps its own license:

- `CMakeLists.txt`, `main/`, `partitions.csv`, `upstream/`: Espressif `ot_rcp` example, CC0-1.0
- the firmware binary contains ESP-IDF (Apache-2.0), OpenThread (BSD-3-Clause) and further
  components under their respective licenses

The noncommercial restriction therefore applies only to this project's own files, not to
ESP-IDF, OpenThread or the Espressif example.

Required Notice: Copyright 2026 5treamer

Written with Claude.
