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
- The launcher is always installed: `parts/…/MtkLauncher3.apk` is the dark variant, `parts/launcher_light.apk` is the light one: no `setTheme` call in `SettingsActivity.onCreate` and no black popup menus (next line). Any other launcher change must be made in both, with both hashes in `customize.sh`.
- Dark variant only: the home screen options menu and the icon shortcuts popup are always black. `views/M308Popup` inflates them with `LauncherThemeDark` (the workspace theme still follows the wallpaper), `ArrowPopup` paints background and arrow black, and `getLauncher`/`fromContext` unwrap any number of `ContextWrapper`s (the `PopupItem` theme adds a second one).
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

## Google services switch

- "Disable Google services" (`services.sh ... google`): vending, gms, gsf; WebView is never touched. Tested by the owner on the player (2026-12-27): no problems, no popups.

## Idle drain: everything known (cause found 2026-12-29, see the end)

Read this whole section and `git log` before proposing anything. The cause is NOT found.

### Symptom

- Screen off, player untouched: about 40-50 mA (1 % in 15-22 min). Normal is about 6-7 mA (1 % in 2 h 11-19 min; "standby about 7 mA" was measured on 2026-12-09, commit 6d8af67 era).
- The bad state starts at boot. It can switch to good by itself 5-140 min after boot; on some boots never (a whole night, 8 h 45 min, stayed bad). Happens without the cable connected since boot.
- Seen with headphones out, Wi-Fi and Bluetooth off, airplane mode on.
- Scale: 1 % is about 14 mAh. Playback for comparison: 100-140 mA.

### Ruled out (do not repeat)

- The Tweaks app and module: the drain is the same with the module disabled (d51aa23, and the owner's own tests).
- Audio warm-up, 0.4 s of 192 kHz silence after boot (built as 0.27, removed in d51aa23, 2026-12-13): no effect.
- `vldo28_1` as the cause or the marker. It once looked so (good state: enabled; bad: disabled; after Poweramp playback `AudioOut_D` went back from 192 to 48 kHz plus a DIRECT `AudioOut_25`; this rested on one good 15 min window and five bad ones). Later: a bad night with `vldo28_1` enabled. Setting its PMIC bit (0x0AA4 bit 1) changes nothing (awake current 54/50/47 vs 49/55/50 mA), and sysfs `state` does not follow that bit.
- Right after boot none of screen off/on, headphones, playback, wheel, Wi-Fi, Bluetooth, sensors, brightness, SD card turns `vldo28_1` on.
- Apps and wakeups: the player sleeps in the bad state (in three hours wakelocks held 18 s, system_server used 3-4 s of CPU). The drain is drawn in suspend.
- RAM, stopping `ril-proxy`: irrelevant.

### Other observations

- Good night measured: CPU awake 17 min of 11 h 35 (2.5 %). Modem still talked in airplane mode: `ttyC0` held the system 7 min 8 s (299 times), 250 `RILJ_ACK_WL`, 259 radio-interface wakeups (every 2-3 min), about 6300 CLDMA_AP interrupts. BackgroundDexOpt ran once for 80 s. 47 suspends in the last 80 min.
- Night 2026-12-27/28: 77 -> 41 % from 22:26 to 09:46, steady ~19 min per percent.
- The percent can lag and then catch up: 36 -> 20 in 16 min at idle. Judge over hours, or by voltage (logged).
- Slow/fast hardware snapshots (2026-12-28): all 28 regulators identical, no real PMIC or pin difference (pins 0/11 are the volume wheel, 147 the 32 kHz clock; VCORE VOSEL 78 vs 88 is DVFS; msdc0 clocks momentary). The good snapshot rests on only about an hour without a percent change. External chips (audio, touch Hynitron, Wi-Fi) were not compared.
- `keys.sh` keeps the keypad on in suspend (`kpd_call_state` 2, since 2026-12-22). The drain is older (2026-12-13), so this is not its origin; its own cost was not measured.
- The owner does not want night tests. Workaround in use: scheduled power off. The percent steps and `current_now` while awake cannot confirm a suspend fix in minutes.

### Tools on hand

- `tools/drain_log.sh`, installed on the player as `/data/adb/service.d/m308-drainlog.sh`: `collect`, `check`, `mark good|bad`, `remove`. A `bad` snapshot (2026-12-28 11:48) and a `good` one (14:02) are stored in `/data/adb/m308_drainlog/`.
- `tools/check_drain.sh`, `log_vldo.sh`, `find_vldo.sh`, `try_vldo.sh`: older, one-off.

### Next step (asked 2026-12-28, results not received yet)

- Look at a real 3 min suspend: `dmesg -c` and `/proc/interrupts` (CLDMA, CCIF) before, cable out, screen off, then `Suspended for`, `[SPM]` lines without `swapper`, and the interrupts again. Hypothesis, not tested: the modem does not sleep and keeps the chip out of deep sleep.
- Sleep check right after a reboot (2026-12-28): about 280 of 300 s suspended (three suspends: 39, 114, 128 s), woken only by EINT; CLDMA_AP 5760 since boot. So suspend itself works and is long. SPM lines (r13 0xe040000, debug_flag 0x11cff) do not show the depth. Next: the modem sleep report behind `ID_DUMP_MD_SLEEP_MODE` in dmesg.
- CLDMA_AP stayed at 5760 across that 5 min suspend: no modem-to-AP traffic in that window. This does not clear the modem (owner's remark, correct): it is one 5 min sample, it is unknown whether the drain was on during it, and the modem may draw power without waking the AP. The kernel logs `[HYN][Error]Set TP to sleep mode mutcap` (touch controller) around suspend, meaning unknown. Next: list I2C chips and their errors.
- I2C chips (2026-12-28): ES9018 DAC at 1-0048, touch hyn_ts at 0-001a, chargers, mt6311, accelerometer MSA311; no I2C errors, HYN suspend/resume complete normally. DAC registers have not been compared between bad and good states yet.
- drain_log.sh now writes `modem=N` (CLDMA_AP interrupts) on every percent line and ES9018 registers (`dac` lines) into snapshots. Older good/bad snapshots have no dac lines.
- DAC registers: player has no i2cdump/i2cget, no /dev/i2c-1 and no regmap for 1-0048, so the dac section in drain_log stays empty. Looking for attributes under es9018_platform / es9018_i2s_dump.
- /sys/devices/platform/soc-audio/es9018-i2s1/ has codec_reg and dapm_widget: drain_log snapshots now read them (`dac` lines). deploy.sh copies module/webroot/index.html to m308-tweaks/assets/webroot/; commit that copy too, a stale one leaves the owner's tree dirty and blocks git pull.
- Result: es9018 codec_reg is empty and dapm_widget only says `PM State: Standby`. The DAC's internal state cannot be read from the running system. Open: compare `modem=` per percent between fast and slow periods in the drain log.
- The first `modem=` values were wrong (-5754): /proc/interrupts sums only online cores. Fixed to read /proc/stat. The 5760/5760 sleep check used /proc/interrupts, so treat it as weak.
- drain_log.sh has `status` (running loggers, modem counter with its /proc/interrupts line, last log lines), writes a `start` line at every start and kills every old loop. Run it end to end against a fake player before handing the owner a changed logger.
- On the player /proc/stat gave 0 for CLDMA_AP (irq 254) while /proc/interrupts showed 4+2+0: do not count modem interrupts. `modem=` is now the sum of event_count of ttyC*/ccci_* in wakeup_sources (lines before 16:10 on 12-28 carry wrong values).
- Log of 2026-12-28 16:14-18:25: first idle percent after boot took 18 min (used=0); its modem=2793 is the modem starting at boot, not drain traffic. From 16:32 to 18:25 modem= was 0, but all those intervals had used=1, so no verdict yet. Need used=0 lines.
- tools/full_dump.sh (start, unplug 10 min, collect | gzip) takes everything readable in one run. Use it instead of more one-off commands; read the archive with grep, not whole.
- 2026-12-28, at the owner's request: drain_log.sh, check_drain.sh and the *_vldo.sh scripts are removed from the repo (see git history) and from the player; only tools/full_dump.sh remains. Mentions of them above are history. The old good/bad snapshots were lost: the save command was wrongly quoted (adb drops the outer quotes, so in `su -c 'a && b'` only `a` runs as root). Send operators to the player through a heredoc on `adb shell su` instead.
- First full_dump (2026-12-28 20:11, 10 min): the player was in suspend 98% of the time (five long suspends, woken only by EINT), no audio stream open, screen off. Fuel gauge `FG_g_fg_dbg_bat_car` (battery_meter sysfs, reset at unplug) went 0 -> -10 (unit taken as mAh: the kernel's suspend-current formula in battery_meter.c uses it so, and 0.1 mAh would be less than the awake time alone costs). That is about 45 mA while asleep, the bad state. So a 10 minute run can measure the drain: normal should give about -1..-3. Not yet confirmed by a good run.
- SD card is inserted and re-initialised on every resume. Removing it has not been tried as a drain test. Next: same 10 min run without the card.
- KEY PAIR (same boot, both full_dump, 10 min): bad 2026-12-28 20:11 (car -10, no playback since boot) and good 2026-12-29 09:26 (car -2, SD card mounted, so the card alone is not the cause). The only audio use between them: Poweramp through headphones 23:20:15-23:22:34, headphones unplugged at 23:22:30, then `hifi_dac=off`. Percent 78 -> 64 overnight fits "bad until then, normal after". Differences in the awake snapshot: GPIO13 output high (bad) / low (good); GPIO149-151 (PMIC audio pins) GPIO mode / function mode; PMIC ZCD_CON0 0x400 / 0, ZCD_CON2 0 / 0x408 (headphone gain, i.e. the path had been used); VCORE DVFS and FG noise. `hifi_dcdc_en set 0/1` is logged alike in both. The older warm-up (d51aa23) played silence without headphones, which is a different path. Hypothesis to test: reboot, headphones in, play 10 s, pause, unplug, then 10 min full_dump; expected car -1..-3.
- CONFIRMED ONCE (2026-12-29 09:47, full_dump): reboot, headphones in, play, pause, unplug -> car -2 over 10 min (normal). GPIO13/97/98/149-151 and PMIC ZCD match the good run. Next test: fresh boot without playback, `echo "-wdout 13 0" > /sys/devices/virtual/misc/mtgpio/pin`, then 10 min run. -2 would mean GPIO13 is the cause and the fix is one write at boot.
- CAUSE FOUND (2026-12-29 10:03, full_dump): fresh boot, nothing played, only `-wdout 13 0` -> car -2, 98% asleep. GPIO13 (headphone DAC power) is left on after boot. ZCD and GPIO149-151 stayed in the "bad" values, so they do not matter. Fix: `module/dac.sh` (once, 60 s after boot_completed, skipped while playing). To verify on the player: installs, pin reads off after boot, sound works afterwards, percent rate over a day.
- Verified on the player (2026-12-29): with module/dac.sh installed the pin reads 13:00000110 after boot and sound works. Left to see: percent rate over a normal day.
- The fix has a switch (Power page, Battery card, `dac.sh set 0|1`, on by default) with a live "DAC powered/off" label, asked by the owner so that users see it works.
- 2026-12-29 bug in dac.sh: after a real reboot with the screen off the pin was switched off only after ~50 min, because toybox `sleep` does not advance in suspend (3% lost in that time; the check with the cable in had passed). Now it holds wake lock m308_dac for the delay and writes `/data/adb/m308_tweaks/dac.log`. Any delayed action in the module needs a wake lock, and must be tried with the cable out.
- Verified 2026-12-29 12:31 with the cable out: dac.log 'after boot: fix=1 pin=0' 83 s after boot.
- 2026-12-29 12:30-14:22 on battery, screen off: 73 -> 72 (batterystats), reboot at 12:43 included. The drain is gone. Android 9 awk on the player fails with 'illegal jump type' on `next`: filter on the PC, not there.
- 0.5 prepared 2026-12-29 (version, changelog); the owner builds and publishes it. The modem switch is labelled "Fix modem drain" at the owner's request, although measurements did not show the modem as a drain cause.
- Owner, 2026-12-29: the player has no SIM and no cellular service; the maker just left the modem running. Turning it off loses nothing, no warning needed in the UI.
- 2026-12-29/30 with the fix (batterystats): night 63 -> 58 in 13 h (normal). But 17:05-19:19 it lost 73 -> 66, screen off, no audio, right after Poweramp playback: the bad rate again. Ended after a later playback session. Hypothesis (not checked): pausing with headphones still plugged leaves GPIO13 on.
- CONFIRMED 2026-12-30: play, pause, headphones left in: all pcm closed, GPIO13 still on. So the boot-only fix is not enough. Before writing a watcher, check that a manual write of 0 in this state survives sleep and that playback still has sound afterwards (the driver logs hifi_dcdc_en on resume and may restore it).
- 2026-12-30: after a manual write of 0 during pause, play gave no sound until replug; writing 1 brought sound back. dac.sh is now a watcher (0.5 s looks; off after 5 s of silence, on when a pcm opens; wake lock exactly while the pin is on). Unreleased, 0.5 beta is already published. To verify on the player: sound on resume, start of the track not cut badly, pin 0 while paused, night and day percent.
- 2026-12-30: the first watcher switched the pin on when a stream opened: painfully loud first moment. Rule: NEVER switch GPIO13 on over an open pcm. Now: off only with the screen off and silence (8 s), on at a key (getevent) or screen on, before the player opens the stream; if a stream wins the race it stays silent until it closes. Unverified on the player: that this removes the burst. Test with headphones off the ears.
- 2026-12-30, on the player with that watcher: no burst. But a play press with the screen off starts music after about 5 s or not at all (faint hiss about 7 s; a second press inside it plays). Cause not known; dac.sh now logs events and switching to logcat (tag m308dac).
- 2026-12-30: a tap on pause right after screen on is lost when the screen.sh redraw follows. Delays cut from 1 s + 1 s to 0.6 s + 0.2 s. To verify: the tap, and that the frozen picture is still fixed.
- 2026-12-30 log of slow play presses (screen off): every key reaches Poweramp in 20 ms and the DAC is on within 90 ms. After a few seconds of pause Poweramp releases the output; the next play opens it 3 times, 1.0-1.2 s inside the audio HAL openOutputStream each, about 3.7 s to sound. The same 1.2 s opens happened right after a reboot with the DAC still powered by stock, so the GPIO13 watcher is not the cause. One press of four: Poweramp logged !mPipeline and never started; DAC then off after 8 s. Hypothesis, not tested: the HAL waits on the switched-off modem (SpeechMessengerECCCI 'MD EPOF'); compare openOutputStream times with the modem on.
- 2026-12-30: modem on vs off, same openOutputStream times (1.20, 1.20, 1.00 s): the modem hypothesis is rejected, do not try it again. !mPipeline is logged on successful cold starts too, so it does not explain the press that did not play. The durations look like fixed waits in the vendor audio HAL (not checked).
- 2026-12-30: CAUSE of the slow cold start: the vendor audio HAL (audio.primary.mt6750.so, 32 and 64 bit) has usleep(200000) six times in a row in AudioALSAStreamOut::set (five for some formats): 1.2 / 1.0 s per stream open. Test copies with 20 ms (64-bit: mov/movk w26 at 0x1120d4, 0x1120dc, 0x11214c, 0x112150; 32-bit: movw/movt r5 at 0x1206f4, 0x1206fc, 0x120768, 0x12076c) are bind mounted until reboot, not yet in the module. Why the maker waits there is unknown: check for pops, a clipped start, loudness. Stock sha256: lib64 d8aa5250…5667, lib d7d8cbc8…e6e8. The library is not committed (proprietary): if the test works, patch it at install time in customize.sh.
- 2026-12-30: owner tested the 20 ms copies: sound about 0.5 s after play, no sound problems heard. Now made at install time by module/hal.sh (from customize.sh); to verify after reboot on the player: both files match the tested sha256.
- 2026-12-30, owner: the DAC-after-pause, screen redraw and audio delay changes go into the 0.5 release (same version). He rebuilds the APK, replaces the release asset and moves tag v0.5-beta on his PC. A device that already runs module 0.5 is not updated by the new app (same version string).
- 2026-12-31: app start took about 5 s: 15 su calls one after another before the first paint (scripts themselves 1.5 s in all, services status 0.64 s, timed on the player). Now the rows are drawn first and preload() in index.html asks everything in one call, side by side. New status rows go into START there. Do not name a shell helper r: it is an mksh alias. Start time on the player not measured yet.
- 2026-12-31, owner: no separate modem switch; "Fix idle drain" (dac.conf, on by default) also turns the modem off through modem.sh, and the widget's third button toggles that switch. Not verified on the player.
- 2026-12-31, on the player: the redraw with 0,0,0,1 showed a white line at the bottom and a jump; 0,0,-1,0 is not seen and DisplayInfo takes it (overscan (0,0,-1,0)). screen.sh uses it now. To verify: a frozen picture still unfreezes (only 0,0,0,1 was confirmed to do it).
- 2026-12-31, owner: with 0,0,-1,0 the screen does not update (DisplayInfo took the value, that was not enough proof). Do not use it again. screen.sh uses 0,0,0,-1 now: seen only slightly, no white line. To verify: unfreezes.
- 2026-12-31: STOCK BUG, silent playback until the knob is turned: the headphone DAC (es9018) volume is Android's master volume, the firmware writes 0 after a headphone replug and again on play (setMasterVolume 0.000000, es9018 volume_map 0). On the player: media volume --set with the same index does nothing, one step and back restores the sound. module/mute.sh does that when the zero appears in logcat. Which part of the firmware writes the zero is unknown. To verify on the player.
- 2026-12-31, on the player, frozen picture: 0,0,0,-1 did not unfreeze, 0,0,0,1 did. Only 0,0,0,1 works, despite its white line; do not try other values without a frozen screen to test on. The freeze came after a wake 2 s after the last redraw, skipped by the 4 s limit: replaced by 'one redraw per off/on'.
- 2026-12-31, on the player, frozen picture: 0,1,0,0 unfreezes and is not seen (visibility test and a real freeze). screen.sh uses it. This replaces the note that only 0,0,0,1 works.
- 2026-12-31, owner wants only 16/24/32 bit in Poweramp: audio_policy_configuration.xml no longer declares FLOAT or 8_24, and deep_buffer no longer declares 32/64/128 kHz. audio_policy.conf (legacy) not touched. To verify on the player: the Poweramp lists, and that Hi-Res still plays.
- 2027-01-02, app: act() in index.html draws the new position before the blocking ksu.exec; refresh() on visibilitychange and focus; battery poll only with the row visible. Tested in Chromium with a fake ksu, not on the player: check that a change made by the widget or the tile shows on return.
- 2027-01-02, app: answers of the status commands are kept in localStorage ('state') and shown before preload() returns; a new status command must go into START to be kept. Not verified on the player: that the WebView paints them before the blocking call, and that the storage survives an app restart.
- 2027-01-02, owner: widget and CPU tile removed (widget.sh, TweaksWidget, PowerTileService, ShapeChanged and their resources); ExpandShade stays, the launcher uses it. The launcher may still send the ShapeChanged broadcast, which now reaches nothing.
- 2027-01-02, black popup menus (dark launcher): not verified on the player. Check both menus over a light wallpaper, their items (text, icons) and that tapping them works.
