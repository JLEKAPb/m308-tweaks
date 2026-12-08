# /deploy - Deploy M308 Tweaks

Runs the full deploy workflow: check, package, build, and install.

## Usage

```bash
/deploy
```

or with `--no-install` flag:

```bash
/deploy --no-install
```

## What it does

1. **Check**: Runs `check.sh` to validate shell scripts, JavaScript, and Android resources
2. **Package**: Packs `module/` into `m308-tweaks/assets/m308-tweaks.zip` with maximum compression
3. **Copy**: Copies `index.html` to `assets/webroot/` for WebView
4. **Build**: Runs `build.sh` to build the APK
5. **Install**: Installs the APK on the device (unless `--no-install` is used)

## Flags

- `--no-install`: Skip the APK installation step. The APK will still be built.

## Example

```bash
/deploy --no-install
# Runs check, packaging, and build, but skips installation
```