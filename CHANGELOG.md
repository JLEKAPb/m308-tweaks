# Changelog

Module and app versions move together. Dates are 2026.

## 0.17 (December)
- Charge limit (Battery section): stops charging at 60 to 90 %, resumes 5 % below the limit. Experimental

## 0.20 (December)
- UI: removed hourglass (⏳ / busy) indicator from Charge limit row; status updates immediately after tapping a new limit
- Internal: charge.sh daemon now handles `loop` branch properly via case dispatcher, fixing pipe execution regression

## 0.21 (December)
- UI text: removed "Charging stops at this level" (chg_hint) from EN/RU; removed "Button service is running/not running"; removed "Changes apply after a reboot" (apply)
- UI text: renamed reboot-hold button from "Hold to reboot" to "Hold to apply" (EN) and "Удерживайте для перезагрузки" to "Удерживайте для применения" (RU)
- UI text: removed apply key and all elements rendering t('apply')
- Internal: charge.sh daemon now handles `loop` branch properly via case dispatcher, fixing pipe execution regression
- Internal: fixed setsid loop start to dispatch `loop` branch, preventing daemon exit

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
