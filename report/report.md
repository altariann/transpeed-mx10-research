# Transpeed 8K MX10 (RK3528): Forensic Report

**Author:** altariann · **Examined:** 13-14 November 2026 · **Version:** 1.0 (December 2026)

> This report comes from a home user's examination of their own device. Raw evidence (partition images, malware binaries, device records) is not published; SHA-256 hashes for verification are in [`../ioc/`](../ioc/). Findings describe this single unit; other batches of the same model may ship different firmware.

## Executive summary

The box shipped from the factory with two backdoors linked to the BADBOX 2.0 command-and-control infrastructure. Between 2024 and 2025 they downloaded and installed at least six separate payloads. One of them was a bandwidth-sharing program (GagaNode) that opens the home Internet connection to third parties; it ran for about 17 hours in total over four days in October-November 2024.

- **Shipped from the factory:** `ttyunos.sh` (downloads and runs a remote script as root whenever the network comes up) and a fake "Superuser" app (downloads and loads remote code modules). None of the 3,646 files on the system partition changed after the 11 November 2023 factory build, so these components are part of the firmware, not a later infection.
- **Proven impact:** GagaNode registered and ran as a node. Other payloads installed: the pirate IPTV apps UniTV and YouCine, a repackaged Netflix TV build, a remote-management and tunnelling agent called `polkitu`, and version 20.0 of the fake Superuser.
- **State at examination:** No proxy activity in the last 90 days (August-November 2026); root traffic was zero. The C2 servers were not delivering payloads, but the mechanisms were still armed and would work again if the servers came back.
- **Unknowns:** There is no traffic record for November 2024 to August 2026. No trace of `polkitu` running was found, but that it never ran cannot be proven. There is no evidence of credential theft.
- **Outcome:** The backdoors were removed and the device hardened ([`../scripts/`](../scripts/)). Permissive SELinux, the `userdebug` build and the March 2023 security patch remain after cleanup.

## Device and method

The examination was done live over ADB with root. Right after the first step (capturing runtime state) the box's access beyond the local network was cut with iptables. No persistent change was made during the examination.

| Property | Value |
| --- | --- |
| Model | Transpeed 8K MX10 (`ro.product.model=MX10`) |
| Board | `B00-MX3596-REV1.3` |
| SoC | Rockchip RK3528 (`rk3528_box`), 4× Cortex-A53, Mali-450 |
| Android | 13 (AOSP, `userdebug`), security patch 2023-03-05 |
| Reported fingerprint | `google/redfin/redfin:12/SP1A.210812.015` (Pixel 5 spoof) |
| Firmware build date | 11 November 2023 |
| RAM / storage | 4 GB / 32 GB (Longsys FORESEE eMMC, verified) |
| Wi-Fi module | SP6330 (AMPAK AP6330 / BCM4330-compatible clone) |
| Vendor signing certificate | `yinwb@on-best.com` |

**Data collected:**

1. Runtime state: processes, network connections, logs, the malware's memory map.
2. Full images of 21 partitions (2.6 GB). Each SHA-256 matched the hash computed on the device. `userdata` was excluded because it holds personal data.
3. Second-stage files under `/data`, Android's 90-day traffic history, package install history and persistent properties.

**Analysis:** Signatures and embedded SDKs of 103 APKs were scanned. Framework code (`services.jar`, `service-connectivity.jar`) was decompiled. ext4 inode timestamps were examined. XOR-encrypted strings in the malware were decoded. Domains found were compared against open threat intelligence.

The scripts used are in [`../scripts/`](../scripts/).

## Finding 1: root backdoor built into the firmware

Every time the box connects to a network, it downloads a remote script over plain HTTP and runs it as root. The mechanism is split across three files so that each looks harmless on its own.

1. **Modified Android service:** `ConnectivityService` in `service-connectivity.jar` runs a check once per second, hidden in the LED update loop. If Wi-Fi or Ethernet is connected it sets `sys.jm.ttyunos=1`.
2. **Init rule:** `/vendor/etc/init/hw/init.rk3528.rc` starts the `ttyunos` service with `user root`, `seclabel u:r:init:s0` when that property is set.
3. **Downloader script:** `/system/bin/ttyunos.sh` waits 20 seconds, then uses a separately added `/system/bin/curl` to fetch `http://jm.ttyunos.com/install-recovery-curl.sh` into `/data/install-recovery.sh` and runs it as root.
4. **Downloaded scripts:** install, uninstall and launch scripts are dropped under `/data/local/shell/` (Finding 3).

**Hidden key codes:** remote-control key codes were added to `PhoneWindowManager` in `services.jar`. Entering 66666 disables the mechanism for the current boot; 44444 and 55555 open the factory test app `JMFactory`.

**Infrastructure:** `ttyunos.com` is on HUMAN Security's [BADBOX 2.0 C2 list](https://www.humansecurity.com/learn/blog/satori-threat-intelligence-disruption-badbox-2-0/). In AlienVault OTX, `jm.ttyunos.com` resolves to 46.165.199.7 and 46.165.199.9 (Leaseweb, Germany), the addresses the box tried to reach ([OTX](https://otx.alienvault.com/indicator/domain/ttyunos.com)).

**Why it matters:** whoever runs the server, or anyone able to tamper with unencrypted traffic (someone on the same network, a spoofed DNS answer), can run any command as root on the box on every connection. On the day of examination the server returned an empty response and a 0-byte file was created.

## Finding 2: fake Superuser and remote code loader

The app with package name `com.koushikdutta.superuser` is not the real Superuser. It is signed with the vendor's `yinwb@on-best.com` certificate, which also signs `com.master.apps` (JmApps) on the box.

| Copy | Version | Location | Size | SHA-256 |
| --- | --- | --- | --- | --- |
| Factory | 2.0 | `/system/app/Superuser` | 64 KB | `aece83d6…2405` |
| Update (16 March 2025) | 20.0 | `/data/app` | 3.2 MB | `d318fb8e…7efb` |

The update embeds an obfuscated SDK named `com.nasa.cook` with XOR-encrypted strings. Decoded, it works like this:

1. Starts as a foreground service on every boot and restarts itself if killed.
2. Sends device data (brand, model, MAC address, Android ID) to `https://dcsdkos.dc16888888.com/sdkbin` with channel code `jm107`.
3. Downloads `letu<version>.jar` from the address in the response, checks its MD5 and runs the class `com.sun.galaxy.lib.OceanInit` through `DexClassLoader`.
4. Reports results to `b.dcsdkos.dc16888888.com/reportcompbin`.

It also contains an embedded ADB client, silent install code using `pm install -r`, and requests install, delete, accessibility, camera and location permissions.

The same SDK, server address and encryption key (`DE252F9A…134D`) were documented in Quokka's report on Uhale digital photo frames ([Cyber Security News](https://cybersecuritynews.com/android-photo-frames-app-downloads-malware/), [Quokka technical report](https://go.quokka.io/hubfs/App-Intel/Technical_Uhale-Digital-Picture-Frame-Security-Assessment.pdf)). `dc16888888.com` is also on HUMAN's BADBOX 2.0 list.

**What happened on this box:** the second-stage `.jar` is not on disk and the app's preference files are empty. Over the last 90 days the app sent at most 1.1 MB per month and received almost nothing, which suggests the server did not deliver a module. On the day of examination it also tried to reach 85.17.155.52 and 46.165.199.9 and timed out.

## Finding 3: payloads installed by the backdoor

After each successful install the backdoor drops a marker file into root-owned `/data/local/install`, `push` and `uninstall` directories. Together with the package history these show 11 separate operations (10 in the table; in addition a `com.master.gaganode` package was installed on 2024-08-01 and was no longer installed at examination). The install scripts check each file's MD5 and only write a marker on a match, so every marker means the install actually happened.

| Date | Payload | What it does | Source | At examination |
| --- | --- | --- | --- | --- |
| 2025-03-16 | `polkitu_android_1` | Remote management and tunnelling agent (below) | `osg.uota.xyz:8080` | On disk; no trace of it running |
| 2025-03-16 | Superuser 20.0 | The loader from Finding 2 | `osg.uota.xyz:8080` | Installed, runs on every boot |
| 2025-03-08 | `com.htc.htcsettings` | Unknown; script no longer present | n/a | Not installed |
| 2025-02-21 | `com.goodsdk.superuser` removed | Earlier loader version cleaned up | n/a | Not installed |
| 2025-01-22 | UniTV (`com.unitvnet.tvod`) | Pirate IPTV, channel `PR-JM-UVnet`; code packed | `app.unitvnet.cloud` | Installed |
| 2025-01-22 | YouCine (`com.world.youcinetv`) | Pirate IPTV, channel `JM-PR`; code packed | `app.do1lhgdc.com` | Installed |
| 2024-12-22 | Katniss (Google voice search) | Installed over the system copy | `osg.uota.xyz:8080` | Later replaced by a Play Store update |
| 2024-10-20 | Netflix TV (`com.netflix.ninja` 2.0) | Re-signed Netflix; public AOSP *media* test key | n/a | Installed; no added code found in the Java layer |
| 2024-10-20 | GagaNode | Bandwidth-sharing node (below) | n/a | On disk; last ran 2024-11-24 |
| 2024-08-01 | Netflix (`com.netflix.mediaclient` 6.26.1) | Identical to the factory copy, Netflix-signed | n/a | Installed |

**GagaNode.** A Go program (`/data/gaganode/gaganode`) and an `agent.sh` that checks and restarts it every 30 seconds were installed. Its config holds the operator account's token and the server `gtxvdqvuweqs.com:5060` (values in [`../ioc/`](../ioc/)). According to its logs it ran on 20 October and 6, 10 and 24 November 2024 for about 17 hours in total and registered with "node started successfully". In between it logged "ip-overlap" and "network speed or environment is bad" errors. The endpoint `18.167.51.106:9090` was used. How many GB were relayed is unknown; no traffic record from that period survives.

**polkitu.** An 11 MB UPX-packed Go program built on the open-source `ehang.io/nps` tunnelling tool. Strings in the packed file show:

- servers `box.polkitu.com` and `remote.polkitu.com:22002`, remote task endpoints (`/box/powerOn`, `/box/uploadNodeTasks`)
- NAT type detection (full cone, symmetric, restricted), SOCKS5, SSH and MQTT code
- task packages `tasklist_arm/gaga_node.tar.bz2` and `ptp.tar.bz2`, and commands `mount -rw -o remount /` and "start reboot system"

In other words, a bot management agent: it can tunnel into the box, make the system partition writable and deploy nodes such as GagaNode. `ttyun.sh` starts it on every boot, and `ttyun.sh` is itself called by the script downloaded from the server. Its working directories (`/data/kpcld`, `/data/local/tmp/.kpcon`) did not exist on the box and it was not in the process list.

## Further weaknesses

Besides the malware, the firmware itself leaves the box unprotected.

| Weakness | Evidence | Consequence |
| --- | --- | --- |
| SELinux off | `androidboot.selinux=permissive` (boot and recovery command lines) | Android's main access control only logs, never blocks |
| Test build | `ro.build.type=userdebug`, `ro.debuggable=1` | Anyone with ADB access can become root |
| World-executable `su` | `/system/xbin/su`, mode `-rwsr-sr-x` | Every app on the box can get root |
| Network ADB | `preinstall.sh` sets `adb_enabled=1` and `persist.sys.wifi.adb=true` on first boot; port 5555 open | Any device on the home network can open a root shell |
| Unlocked bootloader | `ro.boot.flash.locked=0`, `verifiedbootstate=orange` | System partition integrity is not verified |
| Fake identity | Fingerprint `google/redfin` (Pixel 5, Android 12) | Aimed at passing Google's certification checks |
| Old patch level | Security patch 2023-03-05, no vendor updates | Known vulnerabilities remain open |
| Unknown sources | `install_non_market_apps=1`, `verifier_verify_adb_installs=0` | App verification disabled |

Signatures of the preinstalled apps are also a problem. `netflixtv_rk.apk` and `LauncherCustomizer` are signed with AOSP's [public test keys](https://github.com/aosp-mirror/platform_build/tree/main/target/product/security). That Netflix copy is additionally packed with Qihoo 360 Jiagu, so it could not be analysed statically. The bundled Kodi copy (`KDMC.apk`) is also signed with an AOSP test key. The box's own platform key is not a public test key.

## Supply chain: who and why

The evidence shows the backdoors were added when the firmware was built: Android framework code was modified, the trigger was hidden, strings were encrypted and updates were signed with the same key as apps in the firmware. A later infection cannot explain this. The table below summarises which parties the traces on the device point to and how strong the evidence is; no row claims to prove any company's intent.

| Layer | Candidate | Evidence | Confidence |
| --- | --- | --- | --- |
| Hardware maker (ODM) | Shenzhen Tian Xing Chuang Zhan Electronic Co., Ltd (TXCZ) | Ethernet MAC prefix `cc:f3:05` is registered to this company ([maclookup](https://maclookup.app/macaddress/ccf305)); `txcz.product.*` properties on the box; "TXCZ" appears in the FBI's BADBOX 2.0 affected-model list ([list](https://digitpatrox.com/badbox-2-0-android-malware-infects-millions-of-consumer-devices/)) | High (as to who made the board) |
| Firmware integrator | A software supplier using the code "JM"; signer `yinwb@on-best.com` | `sys.jm.*`, `JMFactory`, `JmApps`, `jm107`, `jm.ttyunos.com`, `JM-PR`; `ttyun.sh` shows the same backend also serves Amlogic T950S boxes, Allwinner projectors and the Oranth (Tanix) app | Medium: company name unknown |
| Shared code base | Zhuhai Gecen | Code in `services.jar` that launches the `com.gecen.nature` app | Low: code reuse only |
| Retail brand | Transpeed | No website or firmware support | n/a |
| C2 and monetisation | BADBOX 2.0 operators | `ttyunos.com` and `dc16888888.com` on HUMAN's list; HUMAN names four groups: SalesTracker, MoYu, Lemon, LongTV | High for infrastructure; which group is unclear |

**Revenue models** (from code on the box):

- Pay per install: `JM-PR` channel builds of UniTV and YouCine
- Bandwidth resale: GagaNode credits earnings to the operator's token
- Advertising: `showAdvert` in the Superuser SDK
- Managing a device pool: mass task distribution via polkitu

**Open questions:**

- Which company owns `on-best.com`? The certificate's "BSW View" locality imitates Google's "Mountain View".
- Do WHOIS and passive DNS for `ttyunos.com`, `polkitu.com`, `uota.xyz` and `dc16888888.com` share a registrant?
- Which other devices match the GagaNode token and the build timestamps in `ttyun.sh`?

## Wi-Fi failure (unrelated to the backdoor)

Wi-Fi did not work on this box, and the first question was whether that was related to the backdoor. It is not: nothing in the backdoor code disables Wi-Fi, and the `ConnectivityService` change only reads the Wi-Fi state.

- The firmware's device tree declares an `rtl8822cs` (Realtek) chip; the board carries an **SP6330** (AP6330/BCM4330-compatible clone). Android tries the AIC8800 and Broadcom (`bcmdhd.ko`) drivers in turn; with no card found on the SDIO bus, `wlan0` is never created.
- The properties `txcz.product.wifi.connect=1` and `txcz.product.wifi.level=70` show Wi-Fi passed the factory test, and the owner reports it worked at around 50 Mbps when new.
- In live tests the module did not answer on SDIO at any clock (400-100 kHz) or pin setting (GPIO 106/108). Under Linux (Armbian from SD) it was scanned from 400 kHz down to 187.5 kHz with the same result. On other users' units of the same model the module works under Linux.

**Conclusion: the Wi-Fi module on this unit has a hardware fault** (module, solder joints or power circuit). The firmware has no USB Wi-Fi drivers; the practical fix is Ethernet.

## Timeline

The backdoor became active in August 2024, installed its last payloads in March 2025 and then went quiet. Dates come from file timestamps, marker files, package history, persistent properties and GagaNode logs.

| Date | Event | Evidence |
| --- | --- | --- |
| 2026-11-13 | Examination. `jm.ttyunos.com` returned an empty file; `dcsdkos.dc16888888.com` timed out | 0-byte `/data/install-recovery.sh`, logcat |
| 2026-08 to 2026-11 | No proxy traffic; only ordinary streaming app use | Android traffic history (90 days) |
| 2025-03-16 | Superuser 20.0 and polkitu installed; box marked "active" | Marker files, `persist.sys.jm.active.date=20250316` |
| 2025-03-08 | `com.htc.htcsettings` installed | Marker file |
| 2025-02-21 | Earlier loader `com.goodsdk.superuser` removed | Marker file |
| 2025-01-22 | UniTV and YouCine installed | Marker files, `packages.xml` |
| 2025-01-13 | Box registered in the device count | `persist.sys.jm.count=20250113` |
| 2024-12-22 | Katniss replaced | Marker file |
| 2024-10-20 to 2024-11-24 | GagaNode ran as a node for ~17 hours over four days | GagaNode log |
| 2024-10-20 | GagaNode and Netflix TV (ninja) installed | Marker files, `packages.xml` |
| 2024-08-10 | First remote scripts written under `/data/local/shell` | File timestamps |
| 2024-08-01 | First payloads installed: `com.master.gaganode`, Netflix; `system` mounted writable, no file changed | Marker files, ext4 "last mounted" time |
| 2024-07-29 | First user data on the box (initial setup) | `/data` directory timestamps |
| 2023-11-11 | Firmware built, first factory boot | ext4 creation time, `symbol_thirdpart_apks_installed` |

## Impact assessment

The most serious proven impact is that the home Internet connection was enrolled in a third party's bandwidth network for about 17 hours in October-November 2024. There is no evidence of data theft, but one period is not visible.

| Question | Answer | Basis |
| --- | --- | --- |
| Did the backdoors operate? | **Yes.** At least 11 remote install or uninstall operations | Marker files, package history, MD5-checked scripts |
| Was the connection opened to others? | **Yes, limited.** GagaNode was registered as a node for ~17 h over 4 days; volume unknown | GagaNode log |
| Proxy activity in the last 3 months? | **No.** Root traffic zero | Traffic history, Aug-Nov 2026 |
| Did polkitu run? | **No trace.** No working directories or process; no traffic record for Mar 2025 to Aug 2026 | `/data` listing, `ps` |
| Did the Superuser second stage run? | **No trace on disk.** Server delivered nothing in the last 3 months; earlier unknown | Empty preferences, traffic history |
| Were account passwords stolen? | **No evidence, cannot be excluded.** Sessions were open on a device that could run root code | General risk |
| Were other home devices attacked? | **No evidence.** polkitu can tunnel and run SOCKS5 but no trace of it running | polkitu strings |
| Was the box dangerous before cleanup? | **Yes.** Mechanisms were armed; if the servers returned, or someone took over the domain names, the box could be used again | Findings 1-3 |

## Cleanup and hardening

After a full, verified backup, [`../scripts/03_cleanup.sh`](../scripts/03_cleanup.sh) and [`../scripts/04_harden.sh`](../scripts/04_harden.sh) were applied:

1. Running payloads stopped, second-stage files under `/data` deleted.
2. The fake Superuser, UniTV, YouCine and other backdoor-installed apps uninstalled.
3. On the system partition, `Superuser` and `JmApps` deleted, `ttyunos.sh` replaced with an empty script, known server names sinkholed in `hosts`, `/system/xbin/su` deleted.
4. Encrypted DNS that blocks malware domains (Cloudflare Security) enabled, factory test apps disabled, unknown sources blocked, `preinstall.sh` fixed so it no longer enables ADB, ADB disabled.

**Verification after reboot:** `ttyunos` still fired but the empty script could not execute; `/data/install-recovery.sh` was not created. Superuser, JmApps, `su`, GagaNode, polkitu and `/data/local/shell` did not come back. With the Internet block lifted, only Google, streaming services and Cloudflare DNS connections were seen; none to the Leaseweb addresses.

**Remaining after cleanup:** permissive SELinux (cannot be fixed without repacking the boot image), the `userdebug` build, the modified `services.jar` and `service-connectivity.jar` (inert, since the script they trigger is empty) and the March 2023 security patch.

## Linux alternative

The same device boots Armbian (Hinlink H28K image, vendor 6.1 kernel) from the SD card without touching the internal eMMC. It needs a patched device tree: SD controller, an always-on `vcc_sd` regulator and `dr_mode = "host"` for the blue USB port. Ethernet, HDMI (1080p/720p), both USB ports, audio and Widevine-protected streaming in Chrome (Prime Video) work. Limitation: Chrome cannot use the Mali-450 (OpenGL ES 2.0), so video decoding runs on the CPU. Details in [`../armbian/`](../armbian/).

## Recommendations for owners

- The safest option is to replace the box with a Play Protect certified device.
- If you cannot: check the device with [`../scripts/00_check.sh`](../scripts/00_check.sh); back it up and clean it; use it over Ethernet and, if possible, on a guest network; install apps only from the Play Store; do not sign in to banking or e-mail on it.
- Change the passwords of accounts that were signed in on the box from another device, and sign out of all devices.
- Block the domains in [`../ioc/hosts-blocklist.txt`](../ioc/hosts-blocklist.txt) on your router.
- Do not flash "stock" firmware from other RK3528 boxes onto this device; most comes from the same ecosystem and cannot be trusted without the same audit.

## References

- [HUMAN Security: BADBOX 2.0 and C2 list](https://www.humansecurity.com/learn/blog/satori-threat-intelligence-disruption-badbox-2-0/)
- [AlienVault OTX: ttyunos.com](https://otx.alienvault.com/indicator/domain/ttyunos.com)
- [Cyber Security News: Uhale photo frames and dcsdkos.dc16888888.com](https://cybersecuritynews.com/android-photo-frames-app-downloads-malware/)
- [Quokka: Uhale Digital Picture Frame Security Assessment](https://go.quokka.io/hubfs/App-Intel/Technical_Uhale-Digital-Picture-Frame-Security-Assessment.pdf)
- [VirusTotal: Superuser 20.0](https://www.virustotal.com/gui/file/d318fb8e6a4c51b0046ca9f7d963b75d8197978d395ad8d19d5ae9e49f257efb)
- [AOSP public signing keys](https://github.com/aosp-mirror/platform_build/tree/main/target/product/security)
- [Armbian forum: Transpeed 8K MX10 RK3528 firmware](https://forum.armbian.com/topic/39600-efforts-to-develop-firmware-for-transpeed-8k-ultra-hd-mx10-rk3528-box/)
- [Kaspersky: TV boxes and botnets](https://www.kaspersky.com/blog/android-tv-botnet/55799/)
- [Krebs on Security: GagaNode tag](https://krebsonsecurity.com/tag/gaganode/)
