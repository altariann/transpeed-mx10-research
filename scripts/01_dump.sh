#!/bin/bash
# Forensic acquisition: volatile state, suspicious APKs and a full partition
# backup (userdata excluded). Safe to re-run: verified partitions are skipped.
#
# Usage: bash 01_dump.sh DEVICE_IP
# Output: $OUT (default ./mx10_evidence)
#
# Changes on the device: only temporary iptables rules that cut Internet
# access (local network stays reachable). They disappear on reboot.

DIR="$(cd "$(dirname "$0")" && pwd)"
. "$DIR/lib.sh"

connect "${1:-}"
check_model
pick_root
[ "$ROOT_MODE" = none ] && die "root is required (adb root or su)"

OUT="${OUT:-./mx10_evidence}"
mkdir -p "$OUT"/{volatile,apk,data,partitions}
cd "$OUT" || exit 1
PKG=com.koushikdutta.superuser

if [ ! -s volatile/ps.txt ]; then
  echo "[1/6] Volatile state (processes, connections, logs)"
  R "ps -A -o PID,PPID,USER,NAME,ARGS"        > volatile/ps.txt
  R "netstat -tunap"                          > volatile/netstat.txt
  R "cat /proc/net/tcp /proc/net/tcp6 /proc/net/udp /proc/net/udp6" > volatile/proc_net.txt
  R "getprop"                                 > volatile/getprop.txt
  R "dumpsys package $PKG"                    > volatile/dumpsys_superuser.txt
  R "dumpsys package"                         > volatile/dumpsys_package_all.txt
  R "pm list packages -f -i -U"               > volatile/packages.txt
  R "logcat -d -b all"                        > volatile/logcat.txt 2>&1
  R "mount"                                   > volatile/mount.txt
  R "ls -laZ /system/bin /system/xbin"        > volatile/system_bin_ls.txt
  R "ls -la /dev/block/by-name /dev/block/mapper" > volatile/partitions_ls.txt
  R "cat /proc/partitions"                    > volatile/proc_partitions.txt
  PID=$(R "pidof $PKG" | tr -d '\r')
  for p in $PID; do
    R "cat /proc/$p/maps"                     > "volatile/proc_${p}_maps.txt"
    R "ls -la /proc/$p/fd"                    > "volatile/proc_${p}_fd.txt"
    R "cat /proc/$p/cmdline; echo; cat /proc/$p/status" > "volatile/proc_${p}_status.txt"
  done
else
  echo "[1/6] Volatile state already collected, skipping"
fi

echo "[2/6] Cutting the box off the Internet (private ranges stay reachable)"
R "iptables -C OUTPUT -j DROP 2>/dev/null || { iptables -I OUTPUT 1 -j DROP; for n in 192.168.0.0/16 172.16.0.0/12 10.0.0.0/8; do iptables -I OUTPUT 1 -d \$n -j ACCEPT; done; iptables -I OUTPUT 1 -o lo -j ACCEPT; ip6tables -I OUTPUT 1 -j DROP; ip6tables -I OUTPUT 1 -d fe80::/10 -j ACCEPT; ip6tables -I OUTPUT 1 -o lo -j ACCEPT; }"
R "iptables -S OUTPUT; ip6tables -S OUTPUT" > volatile/iptables_after_block.txt

echo "[3/6] APKs of suspicious apps"
for pkg in $PKG com.master.apps com.fb cm.aptoidetv.pt com.world.youcinetv com.unitvnet.tvod; do
  R "pm path $pkg" | sed 's/package://' | tr -d '\r' | sort -u | while read -r path; do
    [ -z "$path" ] && continue
    RB "cat $path" > "apk/${pkg}__$(echo "$path" | tr '/' '_')"
  done
done

echo "[4/6] Second-stage files and package history"
RB "tar -cf - /data/data/$PKG /data/user_de/0/$PKG 2>/dev/null"              > data/superuser_appdata.tar
RB "tar -cf - /data/local/shell /data/local/install /data/local/push /data/local/uninstall /data/gaganode /data/local/polkitu_android_1 /data/install-recovery.sh 2>/dev/null" > data/stage2.tar
RB "tar -cf - /data/system/packages.xml /data/system/packages.list 2>/dev/null" > data/packages_xml.tar

echo "[5/6] Partitions (userdata/super/cache and whole-disk nodes excluded)"
touch partitions/hashes_verify.txt
DUMP() {  # $1 device path, $2 output name
  local dev="$1" name="$2" remote local_
  if grep -q " $name.img OK$" partitions/hashes_verify.txt; then echo "  - $name (verified, skipped)"; return; fi
  echo "  - $name"
  RB "dd if=$dev bs=4194304 2>/dev/null" > "partitions/$name.img"
  remote=$(R "sha256sum $dev" | awk '{print $1}')
  local_=$(sha256_local "partitions/$name.img")
  if [ "$remote" = "$local_" ]; then
    echo "$local_ $name.img OK" >> partitions/hashes_verify.txt; echo "    hash OK"
  else
    echo "$local_ $name.img MISMATCH device=$remote" >> partitions/hashes_verify.txt; echo "    HASH MISMATCH - re-run the script"
  fi
}
for p in $(R "ls /dev/block/by-name" | tr -d '\r'); do
  case "$p" in userdata|super|cache|mmcblk*) continue;; esac
  DUMP "/dev/block/by-name/$p" "byname_$p"
done
for p in $(R "ls /dev/block/mapper" | tr -d '\r'); do
  case "$p" in control|userdata*|*-verity|*_cow|scratch) continue;; esac
  DUMP "/dev/block/mapper/$p" "logical_$p"
done
# Partition table (first 1 MiB of the eMMC), needed for a full restore
disk=$(R "ls /dev/block | grep -xE mmcblk[0-9]+ | head -1" | tr -d '\r')
[ -n "$disk" ] && RB "dd if=/dev/block/$disk bs=1048576 count=1 2>/dev/null" > partitions/gpt_first_1MB.img

echo "[6/6] Integrity list"
find . -type f ! -name SHA256SUMS.txt -print0 | while IFS= read -r -d '' f; do echo "$(sha256_local "$f")  $f"; done > SHA256SUMS.txt
du -sh ./*
echo
echo "Done: $(pwd)"
echo "Keep this folder private: it contains proprietary firmware, live malware and device data."
echo "The Internet block is removed when the box reboots."
