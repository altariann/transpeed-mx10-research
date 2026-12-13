#!/bin/bash
# Run as root on the MX10 after the first Armbian login.
# Installs a light desktop with auto-login, Chrome (ARM64, with Widevine),
# audio, fonts and an on-screen keyboard, and applies the tuning that made
# video playback smooth on this box.
#
# Usage: bash desktop_setup.sh <desktop-user>

set -euo pipefail
U="${1:?desktop user name}"
id "$U" >/dev/null

apt update
apt install -y xfce4 xfce4-terminal lightdm lightdm-gtk-greeter xserver-xorg mesa-utils \
  pipewire-audio pavucontrol xfce4-pulseaudio-plugin fonts-noto fonts-dejavu fonts-noto-core \
  onboard gsettings-desktop-schemas gir1.2-atspi-2.0 at-spi2-core wget

# Auto-login into XFCE
mkdir -p /etc/lightdm/lightdm.conf.d
printf "[Seat:*]\nautologin-user=%s\nautologin-session=xfce\n" "$U" > /etc/lightdm/lightdm.conf.d/50-autologin.conf

# Google Chrome for Linux ARM64 (bundles Widevine; Prime Video worked in testing)
wget -O /tmp/chrome.deb https://dl.google.com/linux/direct/google-chrome-stable_current_arm64.deb
apt install -y /tmp/chrome.deb
update-alternatives --set x-www-browser /usr/bin/google-chrome-stable || true

# CPU at full speed (governor) on every boot
cat > /etc/systemd/system/cpu-performance.service <<'U'
[Unit]
Description=CPU governor performance
[Service]
Type=oneshot
ExecStart=/bin/sh -c 'for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do echo performance > $c; done'
[Install]
WantedBy=multi-user.target
U
systemctl enable cpu-performance.service

# Per-user: 720p output, on-screen keyboard, Chrome launcher with GPU flags
su - "$U" -c 'mkdir -p ~/.config/autostart ~/.local/share/applications ~/Desktop
printf "[Desktop Entry]\nType=Application\nName=Display 720p\nExec=sh -c \"sleep 2; xrandr --output HDMI-1 --mode 1280x720 --rate 60\"\n" > ~/.config/autostart/display720.desktop
cp /usr/share/applications/onboard.desktop ~/.config/autostart/ 2>/dev/null || true
printf "[Desktop Entry]\nType=Application\nName=Keyboard\nExec=onboard\nIcon=input-keyboard\nTerminal=false\n" > ~/Desktop/keyboard.desktop
chmod +x ~/Desktop/keyboard.desktop
sed "s|^Exec=/usr/bin/google-chrome-stable|Exec=/usr/bin/google-chrome-stable --ignore-gpu-blocklist --use-gl=angle --use-angle=gles --enable-gpu-rasterization|" /usr/share/applications/google-chrome.desktop > ~/.local/share/applications/google-chrome.desktop'

echo
echo "Done. Reboot. After the desktop appears, run once as $U inside the session:"
echo "  xfconf-query -c xfwm4 -p /general/vblank_mode -n -t string -s glx"
echo "  xfconf-query -c xfwm4 -p /general/use_compositing -s true"
echo "(compositor with GLX vsync removes video tearing)"
