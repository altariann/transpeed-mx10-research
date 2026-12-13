# Armbian from SD card on the Transpeed MX10

The box boots Armbian from the SD slot without touching the internal eMMC (remove the card and Android starts as before). Base image: **Armbian community, Hinlink H28K, trixie, vendor kernel 6.1.172, minimal**. The H28K is another RK3528 board; this box needs its own device tree.

## What was changed in the device tree

`rk3528-mx10.dts` starts from the vendor's RK3528 "DEMO1 LP4 V10" tree (the same base as the box's Android DTB) with:

- `mmc@ffc30000` (SD slot) enabled: 4-bit, `cap-sd-highspeed`, `disable-wp`, `no-sdio`, `no-mmc`, the box's own SD pinctrl and clocks.
- A fixed, always-on `vcc_sd` regulator (`vcc-sd-mx10`, GPIO-controlled, 3.3 V) as `vmmc-supply`.
- `dwc3@fe500000`: `dr_mode = "host"` (was `otg`), so the blue USB 3.0 port works as a host port.
- Model string `Transpeed MX10 (RK3528, B00-MX3596-REV1.3)`.

Build the binary with `dtc -I dts -O dtb -o rk3528-mx10.dtb rk3528-mx10.dts`. A pre-built `rk3528-mx10.dtb` is included.

## Steps

1. Download the H28K image from Armbian and verify its checksum.
2. `bash prepare_sd_image.sh <image.img> rk3528-mx10.dtb` (Linux; puts the DTB in the boot partition and sets `fdtfile` and a 1080p `video=` argument in `armbianEnv.txt`).
3. Write the image to an SD card, insert it, power on. Ethernet comes up with DHCP; log in over SSH (`root` / `1234`, Armbian forces a password change).
4. Optional desktop: `bash desktop_setup.sh <user>` (XFCE, auto-login, Chrome ARM64 with Widevine, PipeWire, fonts, on-screen keyboard, CPU governor, 720p).

## What works

| Part | Status |
| --- | --- |
| Ethernet | Works |
| HDMI | Works; EDID is read. The vendor kernel has no fbdev console, so the screen stays black until X/Wayland starts. |
| USB 2.0 / USB 3.0 | Both work (USB 3.0 needs `dr_mode = "host"`) |
| SD card, eMMC | Work |
| Audio over HDMI | Works with PipeWire |
| GPU (Mali-450, Lima) | Desktop uses it (OpenGL 2.1 / ES 2.0) |
| Chrome | Runs, Widevine DRM plays (Prime Video tested). GPU acceleration is unavailable (Chrome needs ES 3.0), video decoding is on the CPU. |
| Hardware video decoder | Present (`/dev/mpp_service`, `/dev/rga`) but not usable from Chrome |
| Wi-Fi | Not working on the examined unit (hardware fault, see report) |
| IR remote | Not tested |

## Playback tuning that helped

- Output at 1280×720@60 instead of 1080p/1440p (less scaling work).
- CPU governor `performance` (2.0 GHz); temperature settled at 66–69 °C under continuous playback.
- Chrome flags: `--ignore-gpu-blocklist --use-gl=angle --use-angle=gles --enable-gpu-rasterization`.
- The *enhanced-h264ify* extension on YouTube (forces H.264 instead of VP9/AV1).
- XFCE compositor on with `vblank_mode=glx` to remove tearing.

YouTube live streams were smooth at 720p; Android with the hardware decoder is still the better choice for everyday use on this box.
