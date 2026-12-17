# HyperOS to AOSP Package Installer

A systemless **Magisk / KernelSU / APatch** module that hides the HyperOS Package Installer (`com.miui.packageinstaller` at `/product/priv-app/MIUIPackageInstallerVariants`) so HyperOS automatically switches to the ROM's built-in Android Package Installer (`/system/priv-app/PackageInstaller/PackageInstaller.apk`, `com.android.packageinstaller`).

## How It Works

1. **Systemless Removal (`REPLACE` + `.replace` & Hybrid Mount VFS):**
   - `customize.sh` verifies that `/system/priv-app/PackageInstaller/PackageInstaller.apk` (or another stock Android/Google PackageInstaller APK) exists before doing anything.
   - Replaces `/product/priv-app/MIUIPackageInstallerVariants` (and any other `MIUIPackageInstaller*` directory found) with an empty `.replace` directory.
   - If KernelSU **Hybrid Mount** is present with VFS support, `customize.sh` automatically sets `hyperos_aosp_packageinstaller` to `default_mode = "vfs"` so it does not conflict with other VFS modules under `/product`.
   - Because the ROM already ships `com.android.packageinstaller` (`SDK 37`) and its `privapp-permissions-platform.xml` whitelist, no external APK needs to be bundled.
2. **HyperOS Fallback (`PackageManagerServiceImpl`):**
   - When `com.miui.packageinstaller` is absent (or not a system app), HyperOS's `PackageManagerServiceImpl.updateDefaultPkgInstallerLocked()` automatically enables `com.android.packageinstaller` and sets it as `mRequiredInstallerPackage` and `mRequiredUninstallerPackage`.
3. **Post-Boot Sync (`service.sh`):**
   - Ensures `com.android.packageinstaller` is installed and enabled across users, clears any old preferred-activity records for `com.miui.packageinstaller`, and uninstalls/disables any leftover `/data/app` update of `com.miui.packageinstaller`.

## Building

```bash
./build.sh
```

Output zip: `dist/hyperos-aosp-packageinstaller-v1.0.0.zip`

## Note on Third-Party Installers & File Managers (HyperOS CN ROM)

- Right after flashing and rebooting, if `com.android.packageinstaller` is the only APK handler (`N == 1`), tapping any `.apk` opens the AOSP Package Installer immediately.
- When multiple APK handlers exist (`N > 1`, e.g., **Universal Installer** is also installed) and no `PreferredActivity` is set yet, HyperOS China ROMs (`!IS_INTERNATIONAL_BUILD`) intercept plain `ACTION_VIEW` (`application/vnd.android.package-archive`) intents in `PackageManagerServiceImpl.hookChooseBestActivity()`—forcing `com.miui.packageinstaller` (when MIUI Optimization is on, resulting in `No activity found` in **HyperOS File Manager**) or `com.android.packageinstaller` (when MIUI Optimization is off).
- **Third-party file managers** (such as MiXplorer) using `Intent.createChooser` / `ACTION_INSTALL_PACKAGE` / `queryIntentActivities`, or sharing via `ACTION_SEND`, bypass that hijack and show both **Package installer** (`com.android.packageinstaller`) and **Universal Installer** normally.
- Once a default `PreferredActivity` is set (or `hookChooseBestActivity` is hooked via LSPosed), `PreferredActivityHelper` resolves it before `hookChooseBestActivity` runs.
