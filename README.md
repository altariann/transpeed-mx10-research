# Transpeed 8K MX10 (RK3528) – firmware backdoor research

Forensic analysis of a **Transpeed 8K MX10** Android TV box (Rockchip RK3528, Android 13) that shipped with firmware-level backdoors tied to the **BADBOX 2.0** infrastructure, plus tools to check, clean and harden the device, and a working **Armbian-from-SD** setup.

| Folder | Contents |
| --- | --- |
| [`report/`](report/) | Full forensic report ([`report.md`](report/report.md)) |
| [`ioc/`](ioc/) | Domains, IPs, SHA-256 hashes, signing certificate, packages, properties; a ready-to-use hosts blocklist |
| [`scripts/`](scripts/) | Check, acquisition, cleanup and hardening scripts (adb) |
| [`armbian/`](armbian/) | Device tree for SD boot, image preparation and desktop setup |
| [`bootanimation/`](bootanimation/) | Generator for a custom boot animation with an original mascot |

## What was found

- **Root downloader in the firmware.** A modified `ConnectivityService` sets `sys.jm.ttyunos=1` when the network is up; an `init` rule then runs `/system/bin/ttyunos.sh` as root, which fetches and executes `http://jm.ttyunos.com/install-recovery-curl.sh` (BADBOX 2.0 C2).
- **Fake "Superuser" app** signed with the vendor key, embedding an obfuscated loader SDK that talks to `dcsdkos.dc16888888.com` and loads remote code (the same SDK was previously documented in Uhale photo frames).
- **Second-stage payloads installed remotely in 2024–2025:** GagaNode bandwidth-sharing node (ran ~17 h), a `polkitu` tunnel/botnet agent, pirate IPTV apps with affiliate channels, a re-signed Netflix build.
- **Weak platform:** permissive SELinux, `userdebug` build, setuid `su`, network ADB enabled on first boot, unlocked bootloader, Pixel 5 fingerprint spoofing, March 2023 security patch.
- The box's broken Wi-Fi is **not** related to the backdoor (hardware fault on this unit).

## Do I have it?

```bash
bash scripts/00_check.sh <box-ip>
```

Block the hosts in [`ioc/hosts-blocklist.txt`](ioc/hosts-blocklist.txt) on your router either way. If you can, replace the box with a Play Protect certified device; if not, see [`scripts/README.md`](scripts/README.md).

## Scope and caveats

Findings come from one unit examined in November 2026. Other batches or sellers may ship different firmware. Statements about the supply chain describe evidence on the device (MAC prefix, certificates, property names), not proven intent of any company. Raw evidence (firmware images, malware binaries, personal device data) is intentionally **not** published; hashes are provided for verification.

---

**Author:** [altariann](https://github.com/altariann) · Licence: code MIT, documentation CC BY 4.0, device tree GPL-2.0-or-later OR MIT (as upstream Rockchip DTS). See [`LICENSE`](LICENSE).
