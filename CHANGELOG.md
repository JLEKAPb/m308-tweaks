# Changelog

Module and app versions move together. Dates are 2026.

## 0.5 (December)
- Launcher, with "Enable Dark Theme" on: the long-press menus of the home screen and of app icons are black, also over a light wallpaper
- The home screen widget and the "CPU profile" quick settings tile are removed; charge limit offers Off, 70, 80 and 90 %; the Hi-Res switch is called "Hi-Res for Poweramp"; no description under "Disable Google services"
- Tweaks app: the last states are shown at once on start and then updated
- Tweaks app: switches move at once; a change that could not be saved returns back and "Could not save" is shown; states are read again on return to the app; the battery is polled only while its row is on the screen
- Hi-Res output: only 16, 24 and 32 bit and the sample rates of the headphone output (44.1 to 192 kHz) are offered; Float, 8.24 bit and 32, 64 and 128 kHz are removed
- Fix for a stock bug: no sound although the track plays, until the volume knob is turned (after headphones are replugged); the volume is now written again at once
- Russian is removed: the app (no EN/RU switch) and the README are in English only
- Tweaks app opens faster: the rows are drawn at once and their states are read with one root call instead of 15
- Tweaks app: shorter rows without descriptions for the drain and screen fixes and the CPU profiles; the modem switch is gone, its job is part of "Fix idle drain"
- Battery: "Fix idle drain" switch (on by default) for the high drain after boot (about 45 mA while asleep): the headphone DAC stayed powered until something was played through the headphones. It also works after a pause: with the screen off and no sound for 8 s the DAC is switched off, and on again at the next key press or screen on. The same switch turns the cellular modem off (Wi-Fi and Bluetooth stay)
- System: "Disable Google services": a separate switch for Google Play, Play services and the Google framework
- "Disable Unnecessary Services" also disables 12 more stock apps (Google backup, sync and setup extras, HTML viewer, live wallpapers), 43 in all; Google Play stays. If the switch was on, turn it on again
- System: "Fix frozen screen" (on by default): the picture no longer stays frozen after the screen is turned on; the redraw is short and not seen, so a tap right after screen on is rarely lost, and it also runs when the screen is turned off and on quickly
- Music starts about half a second after play instead of about 4 s: the maker's audio library waited more than a second on each opening of a sound stream (patched at install time)

## 0.4 (December)
- System: "Disable Unnecessary Services": one switch that disables 31 factory test, backup, location, MMS and similar apps and brings them back; the list is shown in the app
- Launcher: swipe down on the Home screen opens the notification shade (switch "Swipe down for notifications" in Home settings, on by default)
- Fix: the light (dark theme off) launcher now has the same Home settings features as the dark one
- Buttons: "Pocket lock": with the screen off the Up and Down buttons and the volume wheel do nothing, Power works as usual
- Sound: "Headphones plugged in": nothing, open Poweramp, or open it and play
- Battery: a "Now" row with current, voltage and temperature
- Tweaks app: a switch or a profile dot changes only when tapped itself, not by a tap on the row's text
- Tweaks widget for the home screen (4x1): animation speed, charge limit, modem and CPU profile, switched with a tap; the buttons take the icon shape chosen in Home settings
- Launcher: new "Remove Widget Padding" switch in Home settings (no side margins, no padding around widgets)
- Launcher: "Change icon shape" applies to all icons, old picture icons too; their background continues the icon's own colours, dark icons get a grey one, and the copper frame of the Tweaks icon follows the chosen shape; dark icons like Poweramp get a thin rim
- Launcher: after "Change icon shape" the Home screen restarts at once; the delayed alarm no longer throws you out a few seconds later
- Animation speed: "Off" is now called "Fastest" (it still switches the animations off)
- Launcher: the Home settings features ("Hide app names", "Icon size", "Grid size", "Hide page indicator") work with the dark theme off too; the theme only makes that screen dark or light
- Dark theme: one "Enable Dark Theme" switch instead of three; it switches the Settings app, the volume panel, quick settings and notifications together. It shows "off" after an update if only some of them were on

## 0.32 (December)
- Releases are now published as beta builds
- Labels: "Up Button", "Volume Wheel Speed", "Disable modem (keep Wi-Fi/Bluetooth)"
- Volume panel: the slider follows the value at once, it lagged behind when the wheel was turned fast (not with all SystemUI switches off, that is the stock file)
- Buttons: new "Volume Wheel Speed" setting: one click moves 1 (Default), 2 (Faster) or 4 (Fastest) of the 100 volume steps; applies at once
- Tweaks app: Up and Down are two rows of one "Buttons" card instead of two separate blocks
- Settings: the "Night Light is on" card is gone too; Night Light itself keeps working
- Settings: pop-up lists and dialogs are dark, so their text can be read (the Bluetooth codec list was white on white)
- Settings: the "Airplane mode is on" card at the top of the main screen is gone (part of the Settings App switch)
- No more "Saved. Reboot to apply." line under the switches; errors are still shown
- Home settings of the launcher: new "Icon size" (small, normal, large), "Grid size" (3×3, 3×4, 4×4, 4×5) and "Hide page indicator"
- Home settings of the launcher: "Notification dots" is hidden, "Hide page indicator" sits under "Hide app names"
- Launcher: with "Hide page indicator" on, the icon grid uses the freed space and sits a bit lower
- Home settings of the launcher: new "Hide app names" switch, no names under the icons on the Home screen and in folders (the app list keeps them). Needs the Settings App switch, which installs the patched launcher
- Buttons: Up and Down now wake the player, so they work with the screen off and without the USB cable (pause, then play again minutes later)
- Modem switch: the description says that Bluetooth stays on too, "keep Wi-Fi/Bluetooth"

## 0.31 (December)
- Status bar switches are named after what they do: "Remove Volume Icon" and "Remove Battery Icon"
- No grey flash when the Tweaks app opens: its window is black from the first frame
- New app icon: three faders with copper knobs on a black squircle with a copper outline, the colour of the volume wheel
- Buttons: the row of a button whose action was changed shows "(Reboot to apply)" until the reboot, like the charge limit status
- Dark theme: the Home settings screen of the launcher is dark too; it follows the Settings App switch, and the system Settings theme (framework-res) is dark, so the white flash before the screen opens is gone; the Bluetooth app screens that use it are dark too

## 0.30 (December)
- Buttons: the hold action and the hold time are removed. The Up and Down buttons have one action each and are handled by Android itself (system key layout); the helper process is gone. A change needs a reboot; the panel says so

## 0.29 (December)
- Buttons: a button with a tap action and no hold action is now handled by Android itself (system key layout), so it also works with the screen off. The default Down button (play / pause) works this way. A button with a hold action is still read by the helper process. Changing this needs a reboot; the panel says so

## 0.28 (December)
- Removing the module now restores airplane mode and the radio list if the modem switch was off (new uninstall.sh)
- Power tile: root commands run in the background, no more risk of freezing the shade
- App: a hung root command is killed after 120 s; "root denied" is shown correctly when su is unavailable
- Charge limit: if the limit setting disappears while charging is held, charging is released
- Fixed a typo in the Russian text; removed duplicate modem state reads

## 0.27 (December)
- Dark theme: the search screen of the Settings app (a separate app, SettingsIntelligence) is dark too; it follows the Settings App switch

## 0.26 (December)
- Panel: new Modem switch that turns the cell radio off (Wi-Fi and Bluetooth keep working)

## 0.25 (December)
- Panel: the charge status and the current CPU state are shown in parentheses next to their section titles

## 0.24 (December)
- Setup screen: clear instructions when root access is denied (add Tweaks in Magisk -> Superuser)

## 0.23 (December)
- Fix: service.sh started nothing at boot (an argument was inside the quotes), so the CPU profile, the charge limit and the button service did not start after a reboot; stale pid files are now also ignored

## 0.22 (December)
- CPU profile Max battery: the big cluster is switched off and both clusters are limited to the lowest clock through PPM user limits, which survive CPU hotplug; the profile is re-applied every 2 minutes while it is active
- Measured playback current (Poweramp, one unit, approximate): Default 192 kHz ~135-140 mA, Max battery 192 kHz ~125 mA, Max battery 48 kHz ~100 mA
| Default | 48 kHz | ~100-140 mA |
- Releases are now published as alpha builds
- Tests: PPM limits and watcher, leak check for leftover `power.sh` / `charge.sh` processes; fixed the leak check ending the test run early

## 0.21 (December)
- Panel: removed the Charge limit hint, the "Button service is running / not running" message and the "Changes apply after a reboot" note
- Panel: the reboot-hold button is now called "Hold to apply"

## 0.20 (December)
- Panel: removed the hourglass from the Charge limit row, the status updates right after tapping a new limit

## 0.19 (December)
- Fix: Charge limit no longer freezes the app. The background service is now fully detached (`setsid`) and `charge.sh` has a `loop` entry, so the command returns at once
- Setup screen: the root hint now asks to enable Tweaks in Magisk -> Superuser

## 0.18 (December)
- Project tooling: `deploy.sh`, `check.sh`, `diag.sh`, tests and docs

## 0.17 (December)
- Charge limit (Battery section): pauses charging at 60 to 90 %, resumes 5 % below the limit. Experimental

## 0.16
- Status bar: Center clock toggle

## 0.15
- Status bar: separate toggles for the volume icon and the battery icon (percentage stays visible)
- Toggle logic: on hides the icon

## 0.14
- Standalone **Tweaks** app (WebView panel, Magisk module inside, setup screen)
- Quick settings tile "CPU profile"
- Interface size buttons, animation speed, single-screen layout

## 0.13
- CPU Max battery keeps the lowest frequency also with the screen off (PPM `LCM_OFF` policy released)

## 0.10 to 0.12
- Power section with CPU profiles (Max battery, Default, Max performance)
- Hi-Res output for AUX in Poweramp, button remapping, dark theme toggles
