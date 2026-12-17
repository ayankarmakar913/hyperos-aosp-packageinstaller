#!/system/bin/sh
SKIPUNZIP=0

ui_print "- Installing HyperOS to AOSP Package Installer (v1.0.0)..."

# 1. Verify a stock Android/Google PackageInstaller APK exists before hiding MIUI's installer
AOSP_PKG=""
for candidate in \
  /system/priv-app/PackageInstaller/PackageInstaller.apk \
  /system_ext/priv-app/PackageInstaller/PackageInstaller.apk \
  /product/priv-app/PackageInstaller/PackageInstaller.apk \
  /product/priv-app/GooglePackageInstaller/GooglePackageInstaller.apk; do
  if [ -f "$candidate" ]; then
    AOSP_PKG="$candidate"
    break
  fi
done

if [ -z "$AOSP_PKG" ]; then
  abort "! Stock Android/Google PackageInstaller APK not found on this ROM. Aborting so APK installation does not break."
fi

ui_print "- Verified stock PackageInstaller: $AOSP_PKG"

# 2. Detect HyperOS/MIUI Package Installer folder(s) dynamically
REPLACE_LIST=""
add_replace() {
  target="$1"
  case " $REPLACE_LIST " in
    *" $target "*) return 0 ;;
  esac
  REPLACE_LIST="$REPLACE_LIST $target"
}

found_miui=false
for base in /system /product /system_ext; do
  for sub in priv-app app; do
    for dir in "$base/$sub"/MIUIPackageInstaller* "$base/$sub"/MiuiPackageInstaller*; do
      [ -d "$dir" ] || continue
      found_miui=true
      case "$dir" in
        /system/*) mod_rel="$dir" ;;
        *) mod_rel="/system$dir" ;;
      esac
      ui_print "- Systemlessly hiding HyperOS installer: $dir"
      add_replace "$mod_rel"
      mkdir -p "$MODPATH$mod_rel"
      touch "$MODPATH$mod_rel/.replace"
    done
  done
done

if [ "$found_miui" = true ] && [ ! -d /product/priv-app/MIUIPackageInstallerVariants ]; then
  rm -rf "$MODPATH/system/product/priv-app/MIUIPackageInstallerVariants" 2>/dev/null || true
elif [ "$found_miui" = false ]; then
  ui_print "- Using default HyperOS installer target: /product/priv-app/MIUIPackageInstallerVariants"
  add_replace "/system/product/priv-app/MIUIPackageInstallerVariants"
  mkdir -p "$MODPATH/system/product/priv-app/MIUIPackageInstallerVariants"
  touch "$MODPATH/system/product/priv-app/MIUIPackageInstallerVariants/.replace"
fi

REPLACE="$REPLACE_LIST"

# 3. Warn if a user-space update exists in /data/app
for d in /data/app/*/com.miui.packageinstaller-* /data/app/com.miui.packageinstaller-*; do
  if [ -d "$d" ]; then
    ui_print "- Found updated com.miui.packageinstaller in /data/app; service.sh will clean it up after reboot."
    break
  fi
done

set_perm_recursive "$MODPATH/system" 0 0 0755 0644 u:object_r:system_file:s0
set_perm "$MODPATH/service.sh" 0 0 0755 u:object_r:system_file:s0

# Configure Hybrid Mount VFS mode automatically when supported (avoids /product overlay conflicts)
# Payload: {"rules":{"hyperos_aosp_packageinstaller":{"default_mode":"vfs","paths":{}}}}
HM_VFS_PAYLOAD="7b2272756c6573223a7b2268797065726f735f616f73705f7061636b616765696e7374616c6c6572223a7b2264656661756c745f6d6f6465223a22766673222c227061746873223a7b7d7d7d7d"

configure_hybrid_mount_vfs() {
  hm_bin=""
  for hm_dir in /data/adb/modules_update/hybrid_mount /data/adb/modules/hybrid_mount; do
    if [ -x "$hm_dir/hybrid-mount" ] && [ ! -f "$hm_dir/disable" ] && [ ! -f "$hm_dir/remove" ]; then
      hm_bin="$hm_dir/hybrid-mount"
      break
    fi
  done

  [ -n "$hm_bin" ] || return 0

  hm_state="$("$hm_bin" install-state 2>/dev/null | tr -d ' \n\r\t')"
  hm_cfg="$("$hm_bin" show-config 2>/dev/null | tr -d ' \n\r\t')"

  case "$hm_cfg" in
    *'"hyperos_aosp_packageinstaller":{"default_mode":"vfs"'*)
      ui_print "- Hybrid Mount: VFS mode already configured."
      return 0
      ;;
  esac

  case "$hm_state" in
    *'"vfs_supported":true'*)
      if "$hm_bin" save-config --payload "$HM_VFS_PAYLOAD" >/dev/null 2>&1; then
        ui_print "- Hybrid Mount: auto-configured hyperos_aosp_packageinstaller to VFS mode."
      else
        ui_print "! Hybrid Mount: failed to set VFS mode; set it manually in Hybrid Mount WebUI."
      fi
      ;;
  esac
}

configure_hybrid_mount_vfs || true

ui_print "- Installation complete! Reboot to apply."
