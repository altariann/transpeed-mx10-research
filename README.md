# Transpeed 8K MX10 (RK3528): BADBOX 2.0 backdoors in the factory firmware

A forensic analysis of a **Transpeed 8K MX10** Android TV box that shipped with root-level backdoors built into its firmware, connected to the **BADBOX 2.0** botnet infrastructure. Over 2024–2025 the box was remotely loaded with a residential-proxy node, a botnet management agent and pirate IPTV apps, with no action from its owner.

This repository contains the full report, indicators of compromise, scripts to check and clean an affected box, and a working way to run Linux on it instead.

> **TL;DR for owners:** if your box is an MX10 (or any cheap RK3528 "8K" box), block the domains in [`ioc/hosts-blocklist.txt`](ioc/hosts-blocklist.txt) on your router today, run [`scripts/00_check.sh`](scripts/00_check.sh), and change the passwords of every account you used on it from another device.

---

## Is this my box?

The examined unit matches all of the following. If yours matches several, assume it is affected.

| Check | Examined unit | How to see it |
| --- | --- | --- |
| Label / box | "8K Ultra HD", "MX10", Transpeed | Packaging, boot logo "8K Ultra HD-MX10" |
| SoC | Rockchip RK3528 | Settings → About, or `getprop ro.board.platform` |
| Android | 13, security patch **2023-03-05** | Settings → About |
| Claims to be | a **Google Pixel 5** (`google/redfin`) | `getprop ro.build.fingerprint` |
| Ethernet MAC prefix | **`cc:f3:05`** (Shenzhen Tian Xing Chuang Zhan Electronic) | Settings → Network → About |
| Preinstalled app | **"Superuser"** (`com.koushikdutta.superuser`) you never installed | Settings → Apps → show system apps |
| Board | `B00-MX3596-REV1.3` | Printed on the PCB |

## How the backdoor works

```mermaid
flowchart LR
    A[Network comes up] --> B["ConnectivityService (modified)<br/>sets sys.jm.ttyunos=1"]
    B --> C["init.rk3528.rc<br/>starts ttyunos as root"]
    C --> D["ttyunos.sh<br/>curl http://jm.ttyunos.com/..."]
    D --> E["/data/install-recovery.sh<br/>runs as root"]
    E --> F["/data/local/shell/*.sh"]
    F --> G[GagaNode proxy node]
    F --> H[polkitu botnet agent]
    F --> I[Pirate IPTV apps]
    F --> J[Superuser 20.0 update]
    K["Fake Superuser app<br/>(factory, vendor-signed)"] --> L["dcsdkos.dc16888888.com<br/>downloads letu*.jar"]
    L --> M["DexClassLoader:<br/>remote code"]
```

Two independent channels, both present from the factory build (11 November 2023):

1. **`ttyunos` root downloader.** Spread across three files so none looks malicious alone: a hook hidden in the LED loop of Android's `ConnectivityService`, an `init` rule that starts a service as root, and a shell script that downloads and executes a remote script over plain HTTP. Hidden remote-control key codes (`66666`, `44444`, `55555`) were added to `PhoneWindowManager`.
2. **Fake "Superuser" loader.** Signed with the vendor key, it carries an obfuscated SDK (`com.nasa.cook`) that registers the device and loads remote Java code. The same SDK, server and key were found earlier in Uhale digital photo frames.

## What actually happened on this box

| When | What |
| --- | --- |
| Nov 2023 | Firmware built with both backdoors |
| Jul 2024 | Box set up in the home |
| Aug 2024 | First remote payloads installed |
| Oct–Nov 2024 | **GagaNode proxy node ran ~17 hours**, renting out the home connection |
| Jan 2025 | Pirate IPTV apps (UniTV, YouCine) pushed with affiliate channel codes |
| Mar 2025 | `polkitu` botnet agent and an updated loader installed; box marked "active" |
| Mar 2025 → | C2 quiet; mechanisms stay armed |
| Nov 2026 | Examined, cleaned and hardened |

No evidence of credential theft was found, but there is no traffic record for November 2024 – August 2026, so it cannot be excluded. Full details, evidence and confidence levels are in the [report](report/report.md).

## Platform weaknesses (even after cleanup)

| | |
| --- | --- |
| SELinux | Permissive (kernel command line) |
| Build type | `userdebug`, root over ADB |
| `su` | Setuid binary in `/system/xbin` (removed by our cleanup) |
| ADB | Enabled over the network on first boot (fixed by our hardening) |
| Bootloader | Unlocked, verified boot state *orange* |
| Security patch | March 2023, no vendor updates |
| App signing | Several system apps signed with **public AOSP test keys** |

## Indicators of compromise (short list)

| Type | Indicator |
| --- | --- |
| Domain | `jm.ttyunos.com`, `dcsdkos.dc16888888.com`, `osg.uota.xyz`, `box.polkitu.com`, `gtxvdqvuweqs.com` |
| IP | `46.165.199.7`, `46.165.199.9`, `85.17.155.52`, `85.17.155.53` (Leaseweb) |
| Package | `com.koushikdutta.superuser` signed by `yinwb@on-best.com` |
| SHA-256 | `d318fb8e6a4c51b0046ca9f7d963b75d8197978d395ad8d19d5ae9e49f257efb` (Superuser 20.0) |
| Property | `sys.jm.ttyunos`, `persist.sys.jm.*` |

Complete lists: [`ioc/`](ioc/) (CSV, hosts file, certificate, file paths).

## What you can do

**Everyone with this kind of box**

1. Block [`ioc/hosts-blocklist.txt`](ioc/hosts-blocklist.txt) on your router, Pi-hole or AdGuard Home.
2. From another device, change the passwords of accounts used on the box and sign out of all devices.
3. Best option: replace it with a Play Protect certified device.

**If you keep it** (requires a computer with `adb`)

```bash
bash scripts/00_check.sh <box-ip>        # read-only: is anything still there?
bash scripts/01_dump.sh <box-ip>         # verified full backup first
bash scripts/03_cleanup.sh <box-ip>      # remove backdoors (writes /system)
adb reboot
bash scripts/04_harden.sh <box-ip>       # DNS filtering, disable ADB, etc.
```

Read [`scripts/README.md`](scripts/README.md) first. The cleanup modifies the system partition; it refuses to run without a verified backup and on other models.

**Or run Linux instead** — the box boots Armbian from an SD card without touching Android. Ethernet, HDMI, USB, audio and Widevine playback in Chrome work. See [`armbian/`](armbian/).

## Repository layout

| Folder | Contents |
| --- | --- |
| [`report/`](report/report.md) | Full forensic report: method, findings, supply chain, timeline, impact |
| [`ioc/`](ioc/) | Domains, IPs, hashes, certificate, packages, hosts blocklist |
| [`scripts/`](scripts/) | Check, acquisition, cleanup and hardening (bash + adb) |
| [`armbian/`](armbian/) | Device tree for SD boot (USB 3.0 host, SD slot), image prep, desktop setup |
| [`bootanimation/`](bootanimation/) | Custom boot animation generator with an original mascot |

## Method

Live acquisition over root ADB with the box cut off from the Internet; SHA-256-verified images of 21 partitions (`userdata` excluded for privacy); signature and SDK scan of 103 APKs; decompilation of the framework jars; ext4 timestamp analysis; decoding of XOR-obfuscated strings; correlation with public threat intelligence (HUMAN Security, AlienVault OTX, Quokka).

## Scope and caveats

- Findings describe **one unit** examined in November 2026. Other batches or sellers may ship different firmware.
- Supply-chain statements describe **evidence on the device** (MAC prefix, certificates, property names), not proven intent of any company.
- Raw evidence (firmware images, malware binaries, personal device data) is intentionally **not** published. Hashes are provided so findings can be verified against other samples.
- The scripts are provided as is. Writing to system partitions can make a device unbootable.

## Related research

- [HUMAN Security – BADBOX 2.0](https://www.humansecurity.com/learn/blog/satori-threat-intelligence-disruption-badbox-2-0/)
- [Quokka – Uhale Digital Picture Frame assessment](https://go.quokka.io/hubfs/App-Intel/Technical_Uhale-Digital-Picture-Frame-Security-Assessment.pdf) (same loader SDK)
- [Armbian forum – Transpeed 8K MX10 RK3528](https://forum.armbian.com/topic/39600-efforts-to-develop-firmware-for-transpeed-8k-ultra-hd-mx10-rk3528-box/)
- [Krebs on Security – GagaNode](https://krebsonsecurity.com/tag/gaganode/)

## Contributing

Have an MX10 or another RK3528 box? Run `scripts/00_check.sh` and open an issue with the output (remove your IP addresses first), the firmware build date and the board code. Matching or new indicators from other units are especially welcome.

---

**Author:** [altariann](https://github.com/altariann) · Code: MIT · Documentation: CC BY 4.0 · Device tree: GPL-2.0-or-later OR MIT. See [`LICENSE`](LICENSE).
