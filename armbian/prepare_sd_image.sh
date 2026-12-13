#!/bin/bash
# Put the MX10 device tree into an Armbian Hinlink H28K (vendor 6.1) image
# before writing it to an SD card. Runs on Linux without root (uses debugfs).
#
# Usage: bash prepare_sd_image.sh Armbian_..._Hinlink-h28k_..._vendor_6.1.x_minimal.img rk3528-mx10.dtb
# The image file is modified in place. Then write it to the SD card, e.g.:
#   sudo dd if=IMAGE of=/dev/sdX bs=4M conv=fsync status=progress
# (macOS: diskutil list, then dd to /dev/rdiskN; double-check the target disk!)

set -euo pipefail
IMG="${1:?image}"; DTB="${2:?dtb}"
command -v debugfs >/dev/null || { echo "debugfs missing (apt install e2fsprogs)"; exit 1; }
command -v python3 >/dev/null || { echo "python3 missing"; exit 1; }
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT

# First GPT partition = boot (ext4) in current Armbian Rockchip images
read -r START SIZE < <(python3 - "$IMG" <<'PY'
import struct, sys
f = open(sys.argv[1], 'rb'); f.seek(512); h = f.read(92)
assert h[:8] == b'EFI PART', 'no GPT found'
lba, n, sz = struct.unpack('<QII', h[72:88])
f.seek(lba * 512)
for i in range(n):
    e = f.read(sz)
    first, last = struct.unpack('<QQ', e[32:48])
    if first:
        print(first, last - first + 1); break
PY
)
echo "boot partition: start=$START sectors size=$SIZE sectors"
dd if="$IMG" of="$WORK/boot.ext4" bs=512 skip="$START" count="$SIZE" status=none

KVER=$(debugfs -R "ls -p /" "$WORK/boot.ext4" 2>/dev/null | awk -F/ '$6 ~ /^dtb-/ {print $6}' | head -1)
DTBDIR="/${KVER:-dtb}/rockchip"
echo "dtb dir: $DTBDIR"
debugfs -w -R "rm $DTBDIR/rk3528-mx10.dtb" "$WORK/boot.ext4" >/dev/null 2>&1 || true
debugfs -w -R "write $DTB $DTBDIR/rk3528-mx10.dtb" "$WORK/boot.ext4"
debugfs -w -R "set_inode_field $DTBDIR/rk3528-mx10.dtb mode 0100644" "$WORK/boot.ext4"

debugfs -R "cat /armbianEnv.txt" "$WORK/boot.ext4" > "$WORK/env" 2>/dev/null
grep -q '^fdtfile=' "$WORK/env" && sed -i 's|^fdtfile=.*|fdtfile=rockchip/rk3528-mx10.dtb|' "$WORK/env" || echo "fdtfile=rockchip/rk3528-mx10.dtb" >> "$WORK/env"
grep -q '^extraargs=' "$WORK/env" || echo "extraargs=rootwait rootdelay=5 video=HDMI-A-1:1920x1080@60e" >> "$WORK/env"
debugfs -w -R "rm /armbianEnv.txt" "$WORK/boot.ext4" >/dev/null 2>&1
debugfs -w -R "write $WORK/env /armbianEnv.txt" "$WORK/boot.ext4"
debugfs -w -R "set_inode_field /armbianEnv.txt mode 0100644" "$WORK/boot.ext4"
cat "$WORK/env"

dd if="$WORK/boot.ext4" of="$IMG" bs=512 seek="$START" conv=notrunc status=none
echo "Done. Image updated: $IMG"
