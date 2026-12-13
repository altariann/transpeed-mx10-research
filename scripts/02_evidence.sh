#!/bin/bash
# Extra read-only evidence for impact analysis: traffic history, settings,
# package history, crash logs, persistent properties.
# Changes nothing on the device.
#
# Usage: bash 02_evidence.sh DEVICE_IP
# Output: $OUT/extra (default ./mx10_evidence/extra)

DIR="$(cd "$(dirname "$0")" && pwd)"
. "$DIR/lib.sh"

connect "${1:-}"
check_model
pick_root
[ "$ROOT_MODE" = none ] && die "root is required (adb root or su)"

OUT="${OUT:-./mx10_evidence}/extra"
mkdir -p "$OUT" && cd "$OUT" || exit 1

echo "[1/6] Per-UID network statistics (Android keeps ~90 days)"
R "dumpsys netstats detail"   > netstats_detail.txt
RB "tar -cf - /data/system/netstats 2>/dev/null" > netstats_raw.tar

echo "[2/6] Settings, accessibility services, device admins, home app"
for ns in secure global system; do R "settings list $ns" > settings_$ns.txt; done
R "dumpsys accessibility"      > accessibility.txt
R "dumpsys device_policy"      > device_policy.txt
R "cmd role holders android.app.role.HOME" > home_role.txt

echo "[3/6] Package history (including uninstalled packages)"
R "pm list packages -u -f -i -U" > packages_all_incl_uninstalled.txt
for p in $IOC_PKGS com.htc.htcsettings com.google.android.katniss; do
  echo "##### $p"
  R "dumpsys package $p | grep -E \"Package \\[|versionName|firstInstallTime|lastUpdateTime|installerPackageName|codePath\""
done > packages_suspects.txt
RB "tar -cf - /data/system/packages.xml /data/system/packages-warnings.xml /data/system/install_sessions.xml 2>/dev/null" > packages_history.tar

echo "[4/6] Crash logs (dropbox, tombstones, ANR)"
RB "tar -cf - /data/system/dropbox /data/tombstones /data/anr 2>/dev/null" > crashes.tar

echo "[5/6] Persistent properties and network rules"
RB "cat /data/property/persistent_properties" > persistent_properties.bin
R "iptables-save; ip6tables-save; ip rule; ip route show table all" > net_rules.txt 2>&1

echo "[6/6] New executable code under /data since the firmware build"
R "find /data -xdev \\( -name \"*.jar\" -o -name \"*.dex\" -o -name \"*.so\" -o -name \"*.sh\" -o -name \"*.apk\" \\) -newer /system/build.prop 2>/dev/null | grep -v -E \"^/data/(app|dalvik-cache|misc/apexdata)/\" | head -500" > data_new_code_files.txt
R "ls -la /data/local /data/local/tmp /data/adb" > data_dirs.txt 2>&1

echo; ls -la; echo "Done: $(pwd)"
echo "This folder contains personal device data. Do not publish it."
