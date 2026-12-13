# Boot animation

`make_bootanimation.py` builds an Android `bootanimation.zip` (1280×720, 30 fps): a logo fades in, a title and a handwritten "edition" line appear, and an original little TV-box mascot dribbles a ball in and keeps juggling until Android finishes booting.

![example](example_preview.png)

```bash
pip install pillow
python3 make_bootanimation.py --out out --logo my_logo.png \
  --title "ANDROID BOX" --script "Living Room Edition" \
  --tagline "Cleaned and hardened." --footer "Backdoors removed, system hardened." \
  --sans-dir fonts/Poppins --script-font fonts/KaushanScript-Regular.ttf
```

Fonts are not bundled: download Poppins and Kaushan Script (SIL OFL) from Google Fonts, or point to any TTF with the characters you need (accented characters such as ğ, ş, ı work with both).

## Installing on the MX10 (root required)

`/system` on this box has only ~5 MB free. Check the size printed by the script; frames are palette-reduced to keep the zip around 3 MB. A truncated copy will not play.

```bash
adb root; adb connect IP:5555
adb pull /system/media/bootanimation.zip bootanimation.original.zip   # backup, once
adb push out/bootanimation.zip /data/local/tmp/b.zip
adb shell "blockdev --setrw /dev/block/dm-0; mount -o rw,remount /; rm /system/media/bootanimation.zip; cp /data/local/tmp/b.zip /system/media/bootanimation.zip && chmod 644 /system/media/bootanimation.zip; sync; md5sum /data/local/tmp/b.zip /system/media/bootanimation.zip"
# test without rebooting
adb shell "setprop service.bootanim.exit 0; setprop ctl.start bootanim"; sleep 8; adb shell setprop ctl.stop bootanim
adb shell "rm /data/local/tmp/b.zip; settings put global adb_enabled 0"
```

The two md5 values must match. The "8K Ultra HD" picture shown before the animation is a different image (`logo.bmp` inside the boot partition's resource section); changing it means rewriting the boot partition and is not covered here.

The mascot is an original design (not Google's Android robot).
