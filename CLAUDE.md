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
- Always run commands with relative paths from the project root (bash tests/run_tests.sh), never absolute paths and never with "2>&1 || true" wrappers, so permission rules matches.

## Working Agreements
- Serial: `0123456789ABCDEF` — always use `adb -s 0123456789ABCDEF`
- Source of truth: `module/` — `deploy.sh` packs it into `m308-tweaks/assets/m308-tweaks.zip` (generated, git-ignored) and builds `out/tweaks.apk`
- Release bump: change THREE places together: `module/module.prop` (version/versionCode), `APP_MOD` in `module/webroot/index.html`, and `CHANGELOG.md`. After deploy verify with `unzip -p` that `APP_MOD` in APK and version in zip's `module.prop` match, and md5 of `module/charge.sh` equals the one inside the zip
- Never commit or push unless explicitly asked. No force push.
- Never claim success without showing exit code and real output; if a test fails, fix the cause, do not loosen or delete the test or add sleeps just to pass
- `charge.sh`: daemon started with `setsid sh "$0" loop` — dispatcher must keep `loop` branch; `set` must return quickly even through `su -c ... | cat`
- Tests must not leave `charge.sh` daemons running — use `trap cleanup EXIT` in tests/test_charge.sh
- Never commit `*.keystore`. Firmware-derived files (`module/chunks`, `module/parts`, `module/system`) are intentionally in repo; do not add other firmware files without asking
- Use relative paths for commands (`./build.sh`, `bash deploy.sh`)
