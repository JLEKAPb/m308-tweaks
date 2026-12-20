# Tweaks for Oilsky M308 Player

[Русская версия](README.ru.md)

> **Alpha.** The app is still raw: expect rough edges and changes between versions. Releases are published as alpha builds.

![Android 9](https://img.shields.io/badge/Android-9-3ddc84) ![Magisk](https://img.shields.io/badge/Magisk-required-00af9c) ![License](https://img.shields.io/badge/license-MIT-blue)

A settings app for the **Oilsky M308** Hi-Fi player (Android 9, MediaTek MT6750). One screen gives you the tweaks that the stock firmware does not offer: dark system panels, a cleaner status bar, longer battery life, button remapping and Hi-Res output for Poweramp.

<p align="center"><img src="docs/screenshots/panel.png" width="260"> <img src="docs/screenshots/tile.png" width="260"><br><img src="docs/screenshots/battery.png" width="260"> <img src="docs/screenshots/poweramp.png" width="260"></p>


## Features

| Section | What it does |
| --- | --- |
| **Dark theme** | Dark Settings app, volume panel, quick settings and notifications |
| **Status bar** | Hide the volume icon, hide the battery icon (the percentage stays), center the clock |
| **Sound** | Hi-Res Output for AUX in Poweramp (32 bit, 192 kHz) |
| **Animations** | Default, Fast or Off |
| **Buttons** | Set the action of the hardware Up and Down buttons (next, previous, play / pause, screen on/off). Android handles them itself, so they also work with the screen off. A change needs a reboot |
| **Battery** | Charge limit (Off, 60, 70, 80, 85 or 90 %): pauses charging at the chosen level and resumes 5 % below it. Resumes by itself if the cable is unplugged. MediaTek only |
| **CPU power profile** | Max battery (big cores off, little cores at the lowest frequency, also with the screen off), Default, Max performance. Applies instantly |
| **Quick settings tile** | "CPU profile" tile that cycles the three CPU profiles with one tap |
| **App** | English and Russian, interface size (+ / -), hold-to-apply button (reboots the device) |

Dark theme, status bar and Hi-Res changes need a reboot. The CPU profile and the charge limit apply immediately.

## Requirements

- Oilsky M308, tested on firmware `T04_55_HIFI_2_16_2.8inch_Oilsky_V1.0_20260402` (Android 9)
- Unlocked bootloader and **root with Magisk**
- Other Oilsky firmware versions or other MediaTek players may differ in file names and paths. Use at your own risk

## Compatibility and risk

Built and tested **only** on the Oilsky M308, Android 9, firmware `T04_55_HIFI_2_16_2.8inch_Oilsky_V1.0_20260402`.

The module replaces `SystemUI`, `framework-res` and `MtkSettings` (systemlessly, through Magisk) and also overlays the audio policy and the key layout files. When it is installed, it compares the SHA-256 of the stock `SystemUI`, `framework-res` and `MtkSettings` with known values and aborts with "different firmware" on a mismatch, so it should refuse to install on another firmware. The audio policy and key layout files are not hash-checked.

Make a full partition backup before you install anything. Use at your own risk, there is no warranty.

## Install

1. Download `tweaks.apk` from the Releases page and install it: `adb install -r tweaks.apk`
2. Open **Tweaks** and allow root access in Magisk (also open Magisk -> Superuser and make sure Tweaks is enabled there).
3. On the first launch tap **Install module** (the Magisk module is inside the app), then reboot with the hold-to-apply button.
4. Optional: add the **CPU profile** tile to the quick settings panel.

When a new app version carries a newer module, the app offers **Update module**.

## Charge limit

A small background service (`charge.sh`) pauses charging when the battery reaches the chosen level by writing `0 1` to `/proc/mtk_battery_cmd/current_cmd`, and resumes it 5 % below the limit (`0 0`). If the cable is unplugged during the pause, charging is allowed again. It works only on MediaTek devices that have this file. The panel offers Off, 60, 70, 80, 85 and 90 %; the script itself accepts any value from 50 to 99.

## Uninstall

1. In Magisk, remove the **Tweaks** module and reboot. Everything the module changed (system files are replaced systemlessly) goes back to stock.
2. Remove the app: `adb uninstall local.m308.tweaks`
3. If charging ever seems stuck, release it: `adb shell "su -c 'echo 0 0 > /proc/mtk_battery_cmd/current_cmd'"`

## How it works

- **App**: an Android WebView shows a single HTML page (`webroot/index.html`). A tiny bridge exposes `ksu.exec(cmd)`, which runs `su -c cmd`. The app code is written in smali and built with apktool, no Android SDK needed.
- **Module** (`module/`): Magisk module with shell scripts (`power.sh`, `charge.sh`, `keys.sh`, `tweaks.sh`). Status bar and dark theme changes are modified `SystemUI` and framework resources. The needed variants are stored in `chunks/` and assembled on install.
- **Tile**: a `TileService` in the same app that calls `power.sh`.

CPU profile details: the lowest frequency of this CPU is 156 MHz. Max battery sets the MediaTek PPM user limits (`userlimit_max_cpu_core`, `userlimit_max_cpu_freq`): the big cluster gets 0 cores and both clusters are capped at their lowest clock. These limits survive CPU hotplug, unlike plain `scaling_*` settings, which the system resets. With the screen off the PPM policy `LCM_OFF` raises the minimum to 598 MHz, so Max battery switches that policy off too. A small watcher in `power.sh` re-applies the profile every 15 s for the first 5 minutes and then every 2 minutes.

## Battery measurements

How long does the player play music on one charge? We measured the battery current while playing music in Poweramp on battery power, then divided the 1400 mAh battery capacity by that current.

| CPU profile | Poweramp output | Current | Playback time (approx.) |
| --- | --- | --- | --- |
| Default | 192 kHz | ~135-140 mA | ~10 h |
| Default | 48 kHz | ~100-140 mA | ~10-14 h |
| Max battery | 192 kHz | ~125 mA | ~11 h |
| Max battery | 48 kHz | ~100 mA | ~14 h |

These are rough numbers from one player, 15 minutes per row (about +/- 5 mA). Real playback time depends on volume, headphones, screen use and other apps.

What this means:

- **Max battery** gives a small gain: about 8 % longer playback at 192 kHz.
- **48 kHz output** in Poweramp helps much more: about 25 % longer than Default at 192 kHz. The price is that Hi-Res files are resampled down to 48 kHz.
- Most of the current goes to the audio chip, not to the CPU, so the CPU profile alone cannot change much.

## Troubleshooting

- **"Module version differs from the app"**: tap **Update module** and reboot.
- Charge limit status: `wait` = waiting for the limit, `held` = charging is paused, `stopped` = the service is not running (reboot or pick the limit again). Check with: `adb shell su -c 'sh /data/adb/modules/m308_tweaks/charge.sh status'`
- **The Up/Down button does not react while the screen is off** (for example pause works once and then stops): in Poweramp turn on **Notifications** and **Settings > Misc > Keep Service**. Otherwise Poweramp removes its notification and stops its service after a pause, and the media buttons have nothing to control.
- If a status bar icon is hidden by mistake, use the panel switches or run `adb shell su -c 'settings delete secure icon_blacklist'`.

## Known limitations

- Charge limit has been tested on one unit only. Check it on your player before relying on it.
- Only one device and one firmware version have been tested.
- Settings that replace system files apply after a reboot.

## Disclaimer

Modifying system software can break your device. Everything here is provided as is, without any warranty. You are responsible for your own player.

## License

[MIT](LICENSE)

The repo contains files derived from the stock firmware (`module/chunks`, `module/parts`, `module/system`). They belong to their owners (Google/AOSP, MediaTek, Oilsky) and are included only so the module works on the author's firmware. This project is not affiliated with Oilsky or MediaTek. If a rights holder objects, open an issue and the files will be removed. The MIT license covers only the author's own code.
