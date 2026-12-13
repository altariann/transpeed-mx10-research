#!/bin/bash
# Read-only health check for a Transpeed MX10 (or similar RK3528 box).
# Changes nothing on the device. Works best with root (adb root), but most
# checks also run without it.
#
# Usage: bash 00_check.sh DEVICE_IP
#
# Exit code: 0 = no indicator found, 1 = at least one indicator found

DIR="$(cd "$(dirname "$0")" && pwd)"
. "$DIR/lib.sh"

connect "${1:-}"
FORCE=1 check_model   # informational only for the checker
pick_root
echo "Root access: $ROOT_MODE"
echo

HITS=0
hit()  { echo "  [!] $*"; HITS=$((HITS+1)); }
ok()   { echo "  [ok] $*"; }
info() { echo "  [i] $*"; }

echo "== 1. Known malicious packages"
installed=$(adb shell pm list packages -u 2>/dev/null | tr -d '\r' | sed 's/^package://')
for p in $IOC_PKGS; do
  if echo "$installed" | grep -qx "$p"; then hit "package present: $p"; fi
done
[ $HITS -eq 0 ] && ok "none of the known packages found"

echo "== 2. Backdoor files"
for f in /system/app/Superuser /system/app/JmApps /system/xbin/su /data/install-recovery.sh \
         /data/local/shell /data/gaganode /data/local/polkitu_android_1 /data/local/gaganode.tar.bz2; do
  if [ -n "$(R "ls -d $f 2>/dev/null" | tr -d '\r')" ]; then
    hit "exists: $f"
  fi
done
size=$(R "wc -c < /system/bin/ttyunos.sh 2>/dev/null" | tr -d '\r ')
if [ -n "$size" ]; then
  if R "grep -q ttyunos.com /system/bin/ttyunos.sh" >/dev/null 2>&1; then
    hit "/system/bin/ttyunos.sh still downloads from ttyunos.com"
  else
    ok "/system/bin/ttyunos.sh present but neutralised ($size bytes)"
  fi
fi
[ "$ROOT_MODE" = none ] && info "no root: /data paths could not be checked"

echo "== 3. Trigger property and processes"
prop=$(adb shell getprop sys.jm.ttyunos | tr -d '\r')
[ -n "$prop" ] && info "sys.jm.ttyunos=$prop (the trigger is still wired in the framework; harmless only if ttyunos.sh is neutralised)"
procs=$(R "ps -A -o NAME,ARGS" 2>/dev/null | grep -E "gaganode|polkitu|agent.sh|install-recovery" | grep -v grep)
if [ -n "$procs" ]; then hit "suspicious processes:"; echo "$procs" | sed 's/^/      /'; else ok "no suspicious processes"; fi

echo "== 4. Network connections to known C2 addresses"
conns=$(R "cat /proc/net/tcp /proc/net/tcp6" 2>/dev/null)
found=0
for ip in $IOC_IPS; do
  # /proc/net/tcp stores IPv4 as little-endian hex
  hex=$(printf '%02X%02X%02X%02X' $(echo "$ip" | awk -F. '{print $4, $3, $2, $1}'))
  if echo "$conns" | grep -qi "$hex:"; then hit "connection to $ip"; found=1; fi
done
[ $found -eq 0 ] && ok "no connections to known C2 IPs"

echo "== 5. DNS sinkhole and Private DNS"
hosts=$(adb shell cat /system/etc/hosts 2>/dev/null | tr -d '\r')
missing=""
for h in $IOC_HOSTS; do echo "$hosts" | grep -q "$h" || missing="$missing $h"; done
[ -z "$missing" ] && ok "all C2 hosts are sinkholed in /system/etc/hosts" || info "not sinkholed:$missing"
pdns=$(adb shell settings get global private_dns_specifier | tr -d '\r')
info "Private DNS: $pdns"

echo "== 6. Platform weaknesses (informational)"
info "SELinux: $(adb shell getenforce | tr -d '\r')"
info "build type: $(adb shell getprop ro.build.type | tr -d '\r'), security patch: $(adb shell getprop ro.build.version.security_patch | tr -d '\r')"
info "network ADB (persist.sys.wifi.adb): $(adb shell getprop persist.sys.wifi.adb | tr -d '\r')"
info "unknown sources: $(adb shell settings get secure install_non_market_apps | tr -d '\r')"

echo
if [ $HITS -eq 0 ]; then echo "RESULT: no indicators found"; exit 0
else echo "RESULT: $HITS indicator(s) found - see ../report/ and 03_cleanup.sh"; exit 1; fi
