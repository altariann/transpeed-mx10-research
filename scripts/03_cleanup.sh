#!/bin/bash
# Removes the backdoors described in ../report/ from a Transpeed MX10.
#
# Usage: bash 03_cleanup.sh DEVICE_IP
#
# Requirements:
#   - A verified backup made with 01_dump.sh in $OUT (default ./mx10_evidence).
#     The script refuses to run without it.
#   - Root (adb root or the firmware's su). su is deleted at the very end.
#
# WARNING: this writes to the system partition. A mistake on a different
# device or firmware can make it unbootable. You run it at your own risk.
# Log: $OUT/cleanup_log.txt

DIR="$(cd "$(dirname "$0")" && pwd)"
. "$DIR/lib.sh"

OUT="${OUT:-./mx10_evidence}"
connect "${1:-}"
LOG="$OUT/cleanup_log.txt"
mkdir -p "$OUT"
exec > >(tee -a "$LOG") 2>&1
echo "===== $(date) cleanup starting"

check_model
echo "== 0. Preconditions"
[ -s "$OUT/partitions/logical_system.img" ] || die "no verified backup in $OUT (run 01_dump.sh first)"
grep -q "MISMATCH" "$OUT/partitions/hashes_verify.txt" 2>/dev/null && die "backup has hash mismatches, re-run 01_dump.sh"
pick_root
[ "$ROOT_MODE" = none ] && die "root is required"
echo "root via $ROOT_MODE"
# Keep the box off the Internet while cleaning
R "iptables -C OUTPUT -j DROP 2>/dev/null || { iptables -I OUTPUT 1 -j DROP; for n in 192.168.0.0/16 172.16.0.0/12 10.0.0.0/8; do iptables -I OUTPUT 1 -d \$n -j ACCEPT; done; iptables -I OUTPUT 1 -o lo -j ACCEPT; }"

echo "== 1. Stop running payloads"
R "am force-stop com.koushikdutta.superuser; pkill -f gaganode; pkill -f agent.sh; pkill -f polkitu; true"

echo "== 2. Delete second-stage files under /data"
R "rm -rf /data/gaganode /data/local/gaganode.tar.bz2 /data/local/polkitu_android_1 /data/local/install /data/local/push /data/local/shell /data/local/uninstall /data/local/activate /data/local/jmcount /data/install-recovery.sh"

echo "== 3. Uninstall malicious and backdoor-installed apps"
for p in com.koushikdutta.superuser com.goodsdk.superuser com.master.gaganode com.master.polkitu com.master.wm cm.aptoidetv.pt com.world.youcinetv com.unitvnet.tvod; do
  printf "%s: " "$p"; adb shell pm uninstall "$p" 2>&1 | tail -1
done

echo "== 4. Make the system partition writable"
R "blockdev --setrw /dev/block/dm-0 2>/dev/null; mount -o rw,remount /"
R "touch /system/.rwtest && rm /system/.rwtest && echo RW_OK" | grep -q RW_OK || {
  echo "System partition is not writable. /data cleanup done, system steps skipped."; exit 2; }

echo "== 5. Neutralise firmware backdoors"
R "rm -rf /system/app/Superuser /system/app/JmApps"
R "printf \"#!/system/bin/sh\nexit 0\n\" > /system/bin/ttyunos.sh; chmod 755 /system/bin/ttyunos.sh"
R "rm -f /system/preinstall/Aptoide_TV.apk"
R "grep -q dc16888888 /system/etc/hosts || for h in $IOC_HOSTS; do echo \"0.0.0.0 \$h\" >> /system/etc/hosts; done"

echo "== 6. Verify"
R "cat /system/bin/ttyunos.sh; echo ---; tail -12 /system/etc/hosts; echo ---; ls -d /system/app/Superuser /system/app/JmApps 2>&1"

echo "== 7. Remove the world-executable su (last, because older root mode uses it)"
R "sync; rm -f /system/xbin/su; sync; mount -o ro,remount / 2>/dev/null; true"
adb shell ls -la /system/xbin/su 2>&1

echo
echo "===== Cleanup finished. Reboot the box (adb reboot), then run 00_check.sh and 04_harden.sh."
