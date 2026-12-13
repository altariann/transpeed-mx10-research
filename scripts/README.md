# Scripts

Bash scripts run from a computer (macOS or Linux) with Android platform-tools (`adb`), against the box over network ADB. They were written for and tested on one **Transpeed 8K MX10 (RK3528, Android 13, firmware built 2023-11-11)**; the destructive ones refuse to run on other models unless `FORCE=1` is set.

| Script | Changes the device? | What it does |
| --- | --- | --- |
| `00_check.sh` | No | Looks for the packages, files, processes, connections and settings described in the report. Exit code 1 if something is found. |
| `01_dump.sh` | Only temporary iptables rules (Internet cut, gone after reboot) | Volatile state, suspicious APKs, second-stage files and a SHA-256-verified backup of every partition except `userdata`/`super`/`cache`. Re-runnable. |
| `02_evidence.sh` | No | Traffic history, settings, package history, crash logs, persistent properties. |
| `03_cleanup.sh` | **Yes, writes to /system** | Removes payloads and malicious apps, neutralises `ttyunos.sh`, sinkholes the C2 hosts, deletes `su`. Requires a verified backup from `01_dump.sh`. |
| `04_harden.sh` | Yes (reversible) | Private DNS (Cloudflare Security), disables factory test apps, blocks unknown sources, stops `preinstall.sh` from re-enabling network ADB, disables ADB. |

```bash
bash 00_check.sh 192.168.1.50                 # what is on my box?
OUT=~/mx10_evidence bash 01_dump.sh 192.168.1.50
OUT=~/mx10_evidence bash 02_evidence.sh 192.168.1.50
OUT=~/mx10_evidence bash 03_cleanup.sh 192.168.1.50 && adb reboot
bash 00_check.sh 192.168.1.50
OUT=~/mx10_evidence bash 04_harden.sh 192.168.1.50
```

**Before you start:** enable USB debugging (Settings → Device Preferences → About → press *Build* 7 times → Developer options). On this firmware ADB listens on port 5555 by default.

**Keep the evidence folder private.** It contains proprietary firmware, live malware samples and personal device data (accounts, app list, network history).

**Disclaimer:** provided as is, without warranty. Writing to system partitions can make a device unbootable; keep the backup and a recovery path (Rockchip loader mode / RKDevTool, or an SD-card Linux, see `../armbian/`).
