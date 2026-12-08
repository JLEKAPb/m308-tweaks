# Tweaks for Oilsky M308 (Android 9, MT6750, Magisk root)

## Building & Installing
- `/deploy` - Full deploy workflow: check → package → build → install
- `/deploy --no-install` - Check, package, build only (skip install)
- `/diag` - Device diagnostic collector

## Project Structure
- `.git` - Git repository
- `module/` - Source of truth (extracted from zip)
- `m308-tweaks/` - Android project
- `tests/` - Test suite for shell scripts
- `deploy.sh` - One-command deploy script
- `check.sh` - Pre-deploy validation script
- `diag.sh` - Diagnostic collector

## Rules
- Never edit `m308-tweaks/assets/m308-tweaks.zip` manually. Always run `deploy.sh` to rebuild.
- Always run `check.sh` before any deployment.
- Device serial: `0123456789ABCDEF` - never invent another serial.
- Keep `tweaks.keystore` - updates must be signed with the same key.
- No writing to `/proc/` or `/sys/` on device (use stubbed tests).
- Webroot lives in `module/webroot/index.html` - copied to `assets/webroot/` during build.

## Logging
- Run `/diag` to collect device diagnostics into `diag/` directory.

## Commands
- `git status` - Show current branch and commits
- `git log` - Show commit history
- `git add . && git commit -m "msg"` - Add and commit changes
- `git push` - Push to remote
- `adb -s 0123456789ABCDEF install -r out/tweaks.apk` - Install APK
- `adb -s 0123456789ABCDEF uninstall com.oilsky.tweaks` - Uninstall APK
- Always run commands with relative paths from the project root (bash tests/run_tests.sh), never absolute paths and never with "2>&1 || true" wrappers, so permission rules match.
