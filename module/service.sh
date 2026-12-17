#!/system/bin/sh
MODDIR="${0%/*}"
LOGFILE="$MODDIR/service.log"

log_msg() {
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null || echo 'boot')" "$1" >> "$LOGFILE"
}

wait_for_boot() {
  count=0
  while [ "$count" -lt 90 ]; do
    boot="$(getprop sys.boot_completed 2>/dev/null | tr -d '\r\n')"
    if [ "$boot" = "1" ] && pm path android >/dev/null 2>&1; then
      return 0
    fi
    sleep 2
    count=$((count + 1))
  done
  return 1
}

main() {
  : > "$LOGFILE" 2>/dev/null || true
  if ! wait_for_boot; then
    log_msg "Timed out waiting for sys.boot_completed / PackageManager"
    return 1
  fi

  # Safety guard: check whether stock PackageInstaller APK / uninstalled package record exists
  if [ ! -f /system/priv-app/PackageInstaller/PackageInstaller.apk ] && \
     ! pm list packages -u 2>/dev/null | grep -qx 'package:com\.android\.packageinstaller'; then
    log_msg "ERROR: com.android.packageinstaller APK/package not found; aborting runtime sync."
    return 1
  fi

  users="$(cmd user list 2>/dev/null | sed -n 's/.*UserInfo{\([0-9][0-9]*\):.*/\1/p')"
  [ -n "$users" ] || users="0"

  for u in $users; do
    cmd package install-existing --user "$u" com.android.packageinstaller >> "$LOGFILE" 2>&1 || true
    pm enable --user "$u" com.android.packageinstaller >> "$LOGFILE" 2>&1 || true
  done

  if ! pm path com.android.packageinstaller >/dev/null 2>&1; then
    log_msg "ERROR: com.android.packageinstaller still not active after install-existing; skipping MIUI cleanup."
    return 1
  fi

  # Clear preferred-activities and remove any residual /data/app update of com.miui.packageinstaller
  cmd package clear-package-preferred-activities com.miui.packageinstaller >> "$LOGFILE" 2>&1 || true
  miui_path="$(pm path com.miui.packageinstaller 2>/dev/null || true)"
  if [ -n "$miui_path" ]; then
    case "$miui_path" in
      package:/product/*|package:/system/*|package:/system_ext/*)
        log_msg "WARNING: system MIUI installer still visible ($miui_path); check mount metamodule."
        ;;
      *)
        log_msg "Residual user-space com.miui.packageinstaller detected ($miui_path); removing..."
        pm uninstall com.miui.packageinstaller >> "$LOGFILE" 2>&1 || true
        if pm path com.miui.packageinstaller >/dev/null 2>&1; then
          for u in $users; do
            pm uninstall --user "$u" com.miui.packageinstaller >> "$LOGFILE" 2>&1 || true
            pm disable-user --user "$u" com.miui.packageinstaller >> "$LOGFILE" 2>&1 || true
          done
        fi
        ;;
    esac
  else
    log_msg "com.miui.packageinstaller is cleanly hidden."
  fi

  log_msg "Active com.android.packageinstaller: $(pm path com.android.packageinstaller 2>/dev/null | tr '\n' ' ')"
}

( main ) >/dev/null 2>&1 &
