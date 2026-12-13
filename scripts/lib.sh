#!/bin/bash
# Shared helpers for the MX10 scripts. Source it, do not run it.
#
# Environment:
#   OUT    output directory (default: ./mx10_evidence)
#   FORCE  set to 1 to skip the device model check (not recommended)

set -u

die() { echo "ERROR: $*" >&2; exit 1; }

# connect <ip>  -> connects over network ADB and selects the device
connect() {
  local ip="${1:?usage: $0 DEVICE_IP}"
  export ANDROID_SERIAL="$ip:5555"
  command -v adb >/dev/null || die "adb not found (install Android platform-tools)"
  adb connect "$ANDROID_SERIAL" >/dev/null
  adb get-state >/dev/null 2>&1 || die "cannot reach $ANDROID_SERIAL (is network ADB / USB debugging enabled?)"
}

# Choose a way to run commands as root:
#   adbroot  -> 'adb root' works (userdebug builds)
#   su       -> fall back to the setuid /system/xbin/su shipped with the firmware
#   none     -> no root (read-only checks still partially work)
ROOT_MODE=none
pick_root() {
  adb root >/dev/null 2>&1; sleep 3; adb connect "$ANDROID_SERIAL" >/dev/null 2>&1
  if [ "$(adb shell id -u 2>/dev/null | tr -d '\r')" = "0" ]; then ROOT_MODE=adbroot; return; fi
  if adb shell "su 0 id" 2>/dev/null | grep -q "uid=0"; then ROOT_MODE=su; return; fi
  ROOT_MODE=none
}

# R "cmd"   -> run as root, text output. Do not use single quotes inside cmd.
R() {
  case "$ROOT_MODE" in
    adbroot) adb shell "$1" ;;
    su)      adb shell "su 0 sh -c '$1'" ;;
    *)       adb shell "$1" ;;
  esac
}
# RB "cmd"  -> run as root, binary-safe output
RB() {
  case "$ROOT_MODE" in
    adbroot) adb exec-out "$1" ;;
    su)      adb exec-out "su 0 sh -c '$1'" ;;
    *)       adb exec-out "$1" ;;
  esac
}

# Refuse to run on anything that does not look like the examined device.
check_model() {
  local model platform
  model=$(adb shell getprop ro.product.model | tr -d '\r')
  platform=$(adb shell getprop ro.board.platform | tr -d '\r')
  echo "Device: model=$model platform=$platform"
  if [ "${FORCE:-0}" != "1" ]; then
    [ "$model" = "MX10" ] && [ "$platform" = "rk3528" ] || \
      die "this script was written for Transpeed MX10 (RK3528). Set FORCE=1 only if you know what you are doing."
  fi
}

# Hosts and packages linked to the backdoor (see ../ioc/)
IOC_HOSTS="jm.ttyunos.com dcsdkos.dc16888888.com b.dcsdkos.dc16888888.com osg.uota.xyz box.polkitu.com remote.polkitu.com gtxvdqvuweqs.com app.unitvnet.cloud app.do1lhgdc.com"
IOC_IPS="85.17.155.52 85.17.155.53 85.17.70.16 85.17.70.38 46.165.199.7 46.165.199.9 18.167.51.106 47.245.90.36"
IOC_PKGS="com.koushikdutta.superuser com.goodsdk.superuser com.master.apps com.master.gaganode com.master.polkitu com.master.wm com.unitvnet.tvod com.world.youcinetv"

# Portable SHA-256 of a local file
sha256_local() { if command -v sha256sum >/dev/null; then sha256sum "$1" | awk '{print $1}'; else shasum -a 256 "$1" | awk '{print $1}'; fi; }
