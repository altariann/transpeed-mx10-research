#!/bin/bash
# Hardening after 03_cleanup.sh. Every step can be undone (see the end).
# The last step disables ADB, so the connection drops.
#
# Usage: bash 04_harden.sh DEVICE_IP
# Log: $OUT/harden_log.txt (default ./mx10_evidence)

DIR="$(cd "$(dirname "$0")" && pwd)"
. "$DIR/lib.sh"

OUT="${OUT:-./mx10_evidence}"
connect "${1:-}"
mkdir -p "$OUT"
exec > >(tee -a "$OUT/harden_log.txt") 2>&1
echo "===== $(date) hardening starting"

check_model
pick_root
[ "$ROOT_MODE" = adbroot ] || die "adb root is required (run 03_cleanup.sh first; it removes su)"
S() { adb shell "$1"; }

echo "== 1. Encrypted DNS that blocks known malware domains (Cloudflare 1.1.1.2)"
S "settings put global private_dns_mode hostname; settings put global private_dns_specifier security.cloudflare-dns.com"
S "settings get global private_dns_specifier"

echo "== 2. Disable factory test / vendor update apps (not deleted)"
for p in com.fb android.rockchip.update.service com.rockchip.devicetest com.cghs.stresstest com.example.changeled; do
  printf "%s: " "$p"; S "pm disable-user --user 0 $p" 2>&1 | tail -1
done

echo "== 3. Disable the bundled Kodi copy signed with the public AOSP test key"
printf "org.xbmc.kodi: "; S "pm disable-user --user 0 org.xbmc.kodi" 2>&1 | tail -1

echo "== 4. Block installs from unknown sources, enable verification"
S "settings put secure install_non_market_apps 0; settings put global verifier_verify_adb_installs 1; settings put global package_verifier_enable 1"

echo "== 5. Stop preinstall.sh from re-enabling network ADB after a factory reset"
S "blockdev --setrw /dev/block/dm-0 2>/dev/null; mount -o rw,remount /"
S "[ -f /data/local/tmp/preinstall.sh.orig ] || cp /system/bin/preinstall.sh /data/local/tmp/preinstall.sh.orig"
S "sed -i -e 's/adb_enabled 1/adb_enabled 0/' -e 's/persist.sys.wifi.adb \"true\"/persist.sys.wifi.adb \"false\"/' -e 's/install_non_market_apps 1/install_non_market_apps 0/' -e 's/verifier_verify_adb_installs 0/verifier_verify_adb_installs 1/' /system/bin/preinstall.sh"
S "grep -n -E 'adb_enabled|wifi.adb|install_non_market|verifier_verify' /system/bin/preinstall.sh"
S "sync; mount -o ro,remount / 2>/dev/null; true"

echo "== 6. Final check"
S "pm list packages -d | grep -E 'com.fb|rockchip|cghs|changeled|kodi'"
S "ls /system/xbin/su 2>&1; ls -la /system/bin/ttyunos.sh"

echo "== 7. Disable ADB (connection drops here)"
S "setprop persist.sys.wifi.adb false; settings put global adb_wifi_enabled 0; settings put global adb_enabled 0" || true
echo
echo "===== Done. Reboot the box once from the remote."
echo "Undo: enable USB debugging in Developer options, then e.g."
echo "  adb shell pm enable <package>"
echo "  adb shell settings put global private_dns_mode opportunistic"
