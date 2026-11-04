# logs/

Location for Home Assistant logs used in bug analysis. This repository is public: only commit
logs after removing the data listed below. Usually a bug report issue is the better place.

File name: `YYYY-MM-DD_<short-description>.md`, e.g. `2026-11-05_addon-does-not-start.md`

Content (same fields as the "Bug report" issue template):

```markdown
## Versions
- Firmware release (tag) or SHA256 of the flashed merged-binary-*.bin:
- Home Assistant Core:            (Settings > About)
- Home Assistant OS / Supervisor:
- OpenThread Border Router add-on version:

## Add-on configuration
- device:
- baudrate:
- flow_control:
- other changed options:

## Add-on log
(Settings > Add-ons > OpenThread Border Router > Log; complete from add-on start)

## Hardware info (optional)
(Settings > System > Hardware > All hardware > entry usb-Espressif_USB_JTAG...)

## Observation
What was done, what happened, what was expected?
```

Remove before committing or posting:

- network key, PSKc, "Active dataset TLVs"
- the serial number in the device path (contains the board's MAC address)
- IP addresses, host names, network names
