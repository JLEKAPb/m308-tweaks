# /diag - Device Diagnostic Collector

Gathers device diagnostics into a single file in the `diag/` directory.

## Usage

```bash
/diag
```

## What it does

Creates `diag/diag-YYYYMMDD-HHMM.txt` with the following information:

- Module version (from module.prop)
- ui.state
- tweaks.sh status
- power.sh status
- charge.sh status and charge.conf
- Frequencies and governor per cores
- Battery level and status
- Last 30 dmesg lines about charging

## Example

```bash
/diag
# Creates diag/diag-20261208-1230.txt with current diagnostics
```