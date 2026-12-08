# Tweaks for Oilsky M308 (Android 9, MT6750, Magisk root)
- Build and sign: `bash build.sh` (apktool + JDK) -> out/tweaks.apk. Install: `adb install -r out/tweaks.apk`.
- Panel UI: m308-tweaks/assets/webroot/index.html (one page, EN/RU). Module with shell scripts: m308-tweaks/assets/m308-tweaks.zip (power.sh, keys.sh, tweaks.sh, charge.sh).
- App code is smali (Bridge = window.ksu.exec runs `su -c`). The device serial comes from `adb devices`, never invent one.
- Keep the tweaks.keystore file: updates must be signed with the same key.
- Device: Oilsky M308, adb serial 0123456789ABCDEF. Always use `adb -s 0123456789ABCDEF ...`, never another serial.
