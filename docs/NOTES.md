# Developer notes

Context for whoever continues the work (a new chat with an assistant, too). Read this first, then `README.md` and `CHANGELOG.md`.

## Working rules

- The owner writes in Russian; answer in Russian.
- Every command for the owner must be complete and ready to paste. The player is reachable only through commands run on the owner's computer (Omarchy Linux, project in `~/Downloads/m308-tweaks-app`).
- When output is needed, the command writes it to a txt file in `~/Downloads`, filtered down to the lines that are really needed.
- Do not bump the version for every fix. Collect fixes in one version; bump and release only when the owner asks. Do not suggest releases.
- Work directly in `master`, no pull requests.
- Commits are authored as `JLEKAPb <JLEKAPb@users.noreply.github.com>`. No session links in commit messages.
- `tweaks.keystore` and its password never go into the repository.
- State what was verified on the player and what was not.

## Keeping the repository safe

- Before any change: clone fresh or `git pull --ff-only`, then read this file again.
- Before pushing: `git pull --rebase`. If the push is rejected or an APK conflicts, stop and tell the owner; never force-push. APKs cannot be merged: redo the patch on top of the newer APK.
- Look at `git status` and `git diff --stat` before committing, commit only files of the current task.
- At the end of a task, add what was learned to this file and `CHANGELOG.md`.

## Device

- Oilsky M308, MT6750, Android 9 (SDK 28), Magisk root, display 480x640 with density 220.
- Firmware `T04_55_HIFI_2_16_2.8inch_Oilsky_V1.0_20260402`; the maker no longer updates it.
- adb serial `0123456789ABCDEF`, always use `adb -s`.
- A partition backup exists.
- Recovery: `adb shell su -c "touch /data/adb/modules/m308_tweaks/disable"`, then reboot.

## Build and install

`./deploy.sh` runs `check.sh`, packs `module/` into the app, builds and signs `out/tweaks.apk` and installs it. A changed module of the same version is installed like this:

```bash
adb -s 0123456789ABCDEF push m308-tweaks/assets/m308-tweaks.zip /data/local/tmp/m308-tweaks.zip
adb -s 0123456789ABCDEF shell "su -c 'magisk --install-module /data/local/tmp/m308-tweaks.zip'"
adb -s 0123456789ABCDEF reboot
```

The version is in `module/module.prop`, `APP_MOD` in both copies of `index.html` and `CHANGELOG.md`.

## Patching system APKs

- Android 9 verifies only the digest of `AndroidManifest.xml` of a system app. Keep every other stock entry byte-identical and replace only what changed (`classes.dex`, `resources.arsc`, a `res/` file) with `tools/apk_swap.py`.
- Code: `apktool d -r` on the APK in `module/parts/`, edit the smali, `apktool b`, take `classes.dex` out of the result. There is no separate source tree for the patches, the APKs in `module/parts/` are the current state.
- After every change of an APK, update its line in `module/customize.sh`: `check FILE STOCK NEW OLD...`. The previous hash stays in the OLD list, or the module refuses to install over itself.
- `SystemUI` variants are assembled from `module/chunks/` according to `ui.list` (see `tweaks.sh`). The scripts that generated the chunks are not in the repository.
- Volume slider lag: the vendor `VolumeDialogImpl.updateVolumeRowSliderH` called `SeekBar.setProgress(p, true)`; the restarted animation fell behind fast changes (confirmed on the player: animation speed Off removes the lag). Now `setProgress(p)`, a 6 byte in-place edit of the stored `classes.dex` in chunk `c00` plus its checksums and the zip CRC in the variant chunks; previous variant hashes are in `ui.legacy`.
- The app has one "Enable Dark Theme" switch (`tweaks.sh set theme`). It moves what the old three did, so the removed Settings cards also depend on it. `set settings|volume|shade` still work.
- The launcher is always installed: `parts/…/MtkLauncher3.apk` is the dark variant, `parts/launcher_light.apk` is the same without the `setTheme` call in `SettingsActivity.onCreate`. A launcher change must be made in both, with both hashes in `customize.sh`.
- The settings part of the theme switch moves Settings and its search (`SettingsIntelligence`) together; `framework-res` follows "Quick settings and Notifications".

## Findings

- Buttons with the screen off: the keypad driver disables keys in suspend unless `/sys/bus/platform/drivers/mtk-kpd/kpd_call_state` is 2 (`keys.sh`). Tests with the USB cable connected hide the problem, because the player does not sleep.
- RAM is not a problem: about 0.8 of 1.8 GB used, swap untouched.
- Stopping `vendor.ril-proxy` frees no measurable RAM and makes `com.android.phone` work more. Keep it.
- Disabling `com.android.phone` is not tested and considered risky.
- Disabled by the owner with `pm disable-user`: `com.mediatek.engineermode`, `com.teksun.factorytest`, `com.baidu.map.location`, `com.android.emergency`.
- Keep `android.process.media` (music scan), WebView (the Tweaks app) and `com.mediatek.schpwronoff` (scheduled power off).

- Volume: the player has 100 media steps. Changing `ro.config.media_vol_steps` does not work here: it only caps the maximum (tried on the player with 8 and 30).
- Volume wheel speed: `volume.sh` runs `bin/wheeld` (`tools/wheeld.c`, build command in its header; rebuild and commit the binary after a change). It reads only the wheel, the input device `odm:rotary@0` (KEY_NEXTSONG 163 / KEY_PREVIOUSSONG 165, seen with `getevent` on the player; 165 = down is taken from `mtk-kpd.kl`) and presses the volume key 1 or 3 more times on its own uinput keyboard `m308-wheel` (`m308-wheel.kl`). It never reads that keyboard, so it cannot loop. Tested on a 6.8 kernel in QEMU with a 32 bit x86 build, not on the player yet. Devices it watches: `/data/adb/m308_tweaks/wheel.log`.

- Player sensors (`tools/check_features.sh`, 2026-12-25): the battery gauge gives `current_now` in uA (positive while discharging) and `voltage_now` in uV. The jack is input device `ACCDET` (EV_SW 2 = headphones). `lcd-backlight/brightness` is the screen state (one early reading of 0 with the screen "on" was wrong).
- Headphone action: `headphones.sh` waits in `getevent -c 1` (a pipe from `getevent` is buffered); not verified on the player yet.
- Pocket lock (`volume.sh lock`, `bin/wheeld`): grabs `odm:rotary@0` and `mtk-kpd`, repeats keypad keys on a uinput copy also named `mtk-kpd` (so the same `.kl` applies); screen off = `lcd-backlight/brightness` 0 (128 on). Power always passes. Epoll with `EPOLLWAKEUP`. Tested in QEMU only.

- USB DAC mode: not possible with the stock kernel (3.18.119, checked 2026-12-25 with `tools/check_usbdac.sh`). `/proc/config.gz` has only `USB_F_AUDIO_SRC` (sends sound out, the opposite direction), no `F_UAC1` / `F_UAC2`, and no such symbols. The script's `mkdir` test proves nothing here: there is no configfs gadget directory.

- "Disable Unnecessary Services" (`services.sh`): the list is the set that was disabled on the player on 2026-12-26 (`pm list packages -d`); music, SD card and normal use worked. The switch itself is not verified on the player yet. Off brings back every app of the list, also ones disabled by hand before. 2026-12-27: the list is meant for every M308, not only the owner's (who removed many stock apps long ago, so their package list is not the stock one). 12 stock apps added. Kept on purpose: filemanager and schpwronoff (the owner wants them), gms, gsf, vending (Google Play), wallpaperpicker (setting a wallpaper), tts, and system parts (documentsui, location.fused, phone, telecom, contacts, ext.services).
- `pm disable-user` is saved with a delay: `adb reboot` right after it loses the change. Reboot with `svc power reboot`.

- Frozen picture after screen on (old bug of the player, every app): touches work, the app gets them (media state changes), but HWUI frame count and SurfaceFlinger flips stand still; window manager says ON / HAS_DRAWN / not stopped, vsync runs. Not the CPU profile, not HW overlays. `wm overscan 0,0,0,1` then `reset` unfreezes it (confirmed on the player). Likely cause (unproven): the app misses the display state change and still thinks it is off. `screen.sh` does the overscan step on every screen on (events log `screen_toggled` / `power_screen_state`); the watcher fires on the player (`screen.log` written, 2026-12-26); whether the freeze is gone in daily use is still to be seen.

- Freeze root cause not found (2026-12-26, static reading of the firmware's `services.vdex` and `boot-framework.vdex`): `ViewRootImpl.performDraw` skips drawing when its `mDisplayState` is OFF; the display listener, `DisplayManagerGlobal`, `DisplayInfo.copyFrom`, `LogicalDisplay` and the event delivery in `DisplayManagerService` showed nothing unlike AOSP. "The app missed the state change" stays a guess. vdex files hold compact dex: baksmali's command line refuses it, `new CDexBackedDexFile(...)` + `Baksmali.disassembleDexFile` from a small Java program works.

- Confirmed working on the player by the owner (2026-12-26): pocket lock, the headphone plug action and "Disable Unnecessary Services". This replaces the "not verified" remarks about them above.

- Bluetooth receiver (A2DP sink) was tried and removed (2026-12-27). The four booleans in `MtkBluetooth.apk` do start `A2dpSinkService` and pairing works (Settings then needs null checks in `isA2dpDevice`, `isHfpDevice`, `findActiveDevice`), but the connection fails in the native stack: `AVDT_ConnectReq` result 0, `avdt_scb_by_hdl: SCB handle 0 out of range`, then `BTA_AV_OPEN_EVT status=3`. See the reverted commits c4502e3 and 398a694. Do not offer it again without a new idea for `libbluetooth.so`.

## Decisions of the owner

- Releases: versions go 0.4, 0.5, 0.6 and so on since 0.4 (2026-12-26); `versionCode` is 40, 50, 60 and must grow. Tag `v0.N-beta`, title "0.N beta" (alpha up to 0.31). The APK is signed only on the owner's computer, so the release is made there with `gh release create`, notes taken from `CHANGELOG.md`. 0.32 beta was handed to the owner on 2026-12-24; check that the tag exists before adding to 0.32.
- App icon: three faders with copper knobs (the colour of the volume wheel) on a black squircle with a copper outline. PNG files only in `res/mipmap-*`, the generator script is not kept.
- Panel labels: "Remove Volume Icon", "Remove Battery Icon". No "Saved. Reboot to apply." message.
- The button "hold" action was removed on purpose (0.30), do not bring it back.
- The player is used for music (Poweramp); battery life matters most.
- Wi-Fi and Bluetooth stay on when the cell radio is switched off.

- Settings dialogs use `Theme.AlertDialog`; its parent was the light `Theme.DeviceDefault.Settings.Dialog.Alert` (white text on white under the dark theme). It is now `Theme.DeviceDefault.Dialog.Alert`, changed as 4 bytes in `resources.arsc` (parent id `0x010303cc` -> `0x010302d1` in style `0x7f1301c1`), no resource rebuild. Not verified on the player yet.

## Widget

- `TweaksWidget` (smali in the app) shows one line from `module/widget.sh` ("Name:value:highlight;..."), a tap runs `widget.sh toggle anim|charge|modem|cpu`; the logic is in the script (tests/test_widget.sh). The app refreshes it in `onPause`; the launcher sends a broadcast to `ShapeChanged` after "Change icon shape" (the shape is read by `widget.sh` from the launcher prefs, drawn by `TweaksWidget$Shape`). A new module script needs a reboot after install.

## Swipe down

- `touch/M308SwipeDown` in the launcher (switch `pref_m308_swipe_down`, default on, read at each touch) broadcasts to `local.m308.tweaks/.ExpandShade`; the app has `EXPAND_STATUS_BAR`. The launcher cannot get the permission itself: its manifest must stay byte-identical.

## Launcher (Home settings)

- Added switches and lists: "Hide app names", "Icon size", "Grid size", "Hide page indicator", "Remove Widget Padding" (`pref_m308_no_widget_padding`: workspace left/right padding 0 and widget host padding 0); "Notification dots" is hidden.
- The changes are smali inside `MtkLauncher3.apk`. Look for `m308` in `SettingsActivity`, `BubbleTextView`, `InvariantDeviceProfile`, `DeviceProfile`, `PageIndicatorDots`.
- Icon size is applied after the grid fit in `DeviceProfile`, otherwise the fit cancels it.
- "Normal" is 82% of stock: stock already nearly fills a 4x4 cell, so "Large" could not look bigger.
- After a Home settings change the launcher calls `startActivity` and kills itself; an alarm was delayed 5 s and threw the user out of the reopened screen.
- There is no hotseat (size 0): the bottom icons are the last grid row. With "Hide page indicator" the grid also takes the 24dp drag handle space (`updateWorkspacePadding`).
- Stock here never wrapped legacy icons, so the icon shape skipped them. `graphics/M308Shape` (handwritten smali) wraps them when a shape is chosen; Bump the icon DB version (now 0x190000) on every change there. `style()` has three kinds: edge gradient, grey for dark icons, and the Tweaks icon recognised by its copper frame colour (243,183,140).
- Poweramp's icon is adaptive with a black edge; `M308Shape.rim()` strokes the chosen shape around any dark-edged adaptive icon.

## Other

- A cloud chat cannot sign the app (no keystore); the owner builds with `./deploy.sh`.
- The git history was rewritten once (commit authors, session links). The old history is a backup on the owner's computer, `~/m308-tweaks-before-rewrite.git`; do not push it.
- The "Airplane mode is on" card is switched off in `AirplaneModeCondition.refreshState()` of `MtkSettings.apk` (verified on the player).
- The "Night Light is on" card is switched off the same way in `NightDisplayCondition.refreshState()` (not verified on the player yet).
- Also suggested for disabling, not confirmed as done: `com.android.providers.calendar`, `com.android.managedprovisioning`, `com.android.smspush`, `com.android.se`.

## Open

- The cause of the idle battery drain overnight is not found yet. The owner already tested with the module scripts off: it is not caused by the app, do not start there again. Measure a night with `tools/check_drain.sh before` / `after` (auto power off switched off).
- "Disable Google services" (`services.sh ... google`, 2026-12-27): vending, gms, gsf. WebView is never touched (the app runs in it). The owner has these removed already, so disabling and restoring them is not verified on a player.
- "Disable Google services": tested by the owner on the player (2026-12-27), no problems, no popups. This replaces "not verified" above.

## Night drain (measured by the owner with another chat, recorded 2026-12-27)

- Bad state: about 40-50 mA with the screen off (1 % in 15-22 min). Good state: about 6 mA (1 % in 2 h 11-19 min).
- Good goes with the regulator `vldo28_1` being enabled. What enables it is unknown.
- It switches to good by itself 5-140 min after boot, on some boots not at all (one whole night, 8 h 45 min, stayed bad). Happens without the cable.
- In the good night the CPU was awake 2.5 % of the time; the modem still talks to Android in airplane mode, without visible cost.
- Next step: `tools/log_vldo.sh` in `/data/adb/service.d/` to catch the moment of the switch.

- 2026-12-27, 10 minute tests (`tools/find_vldo.sh`, `tools/try_vldo.sh`): none of screen, headphones, playback, wheel, Wi-Fi, Bluetooth, sensors, brightness or SD card turned `vldo28_1` on right after boot. PMIC (MT6351) register 0x0AA4 bit 1 is its enable bit in the kernel headers; setting it changes nothing measurable: awake current 54/50/47 mA with 0, 49/55/50 mA with 2. Sysfs showed `state=enabled` while the bit was 0, so the state does not follow that bit. Do not repeat the bit experiment. Current in suspend, where the drain was seen, cannot be measured in minutes. The owner does not want to run night tests.
- Quiet log without night tests: `tools/drain_log.sh` as `/data/adb/service.d/m308-drainlog.sh` (given to the owner 2026-12-27). After a bad night run it with `collect`; `remove` uninstalls it.
- First quiet-log result (2026-12-27): 88->82 in 115 min with the player unused (about 19 min per percent, the bad rate) while `vldo28_1` was enabled. So `vldo28_1` does not mark the bad state. The log now judges time per percent.
- Night 2026-12-27/28, player untouched: 77 -> 41 % from 22:26 to 09:46, a steady ~19 min per percent (~45 mA). The player slept almost all the time (wakelocks held 18 s and system_server used 3 s per three hours), so this is power drawn in suspend, not apps or wakeups. The log now also keeps regulator and pin states of a slow and a fast percent to compare.
- During that night, per the owner: no headphones, Wi-Fi and Bluetooth off, as in the earlier night tests. So none of the three is needed for the drain.
- Audio warm-up (0.4 s of 192 kHz silence after boot, built as 0.27 on 2026-12-13, removed in d51aa23) did NOT help: `vldo28_1` stayed disabled and the drain stayed. The same commit records that the drain is identical with the module disabled. Do not propose it again. Read `git log` before proposing anything about the drain.
- The drain log snapshot (`drain_log.sh check`) now holds sleep reports from dmesg, regulators, pins, clocks, active devices and all MT6351 registers. Compare a slow and a fast percent.
- When the owner sees the state, snapshot it by hand: `drain_log.sh mark bad` / `mark good`; `collect` then shows the difference.
- 2026-12-28: the percent is not reliable minute to minute: it fell 36 -> 20 in 16 minutes at idle (about 800 mA if real, so most likely the fuel gauge catching up). The log now records the voltage too. A manual `mark bad` snapshot is saved on the player.
- First bad/good comparison (2026-12-28, `mark bad` 11:48 at 20 %, `mark good` 14:02 at 44 %): all 28 regulators identical. Differences: input level (DIN) of pins 0, 11 and 147; VCORE VOSEL 0x0608/0x060C lower in the bad state (78 vs 88, not a cause); msdc0 (eMMC) clocks on in the bad snapshot (likely momentary); fuel gauge counters (noise). Next: find what pins 0, 11, 147 are.
- Those three pins are noise: 0 and 11 are the volume wheel (rotary-encoder, level depends on its position), 147 is the RTC 32 kHz clock output. So the comparison showed no real difference in regulators, pins or PMIC settings (apart from VCORE DVFS). The cause is not visible from what the SoC can read this way; external chips (audio, touch Hynitron, Wi-Fi) were not compared. The good snapshot rests on only about an hour without a percent change.
