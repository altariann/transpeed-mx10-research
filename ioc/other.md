# Other indicators

## Signing certificate (fake Superuser, JmApps)

- Subject: `C=CN, ST=SZ, L=BSW View, O=Android, OU=Android, CN=Android, emailAddress=yinwb@on-best.com`
- SHA-256: `3C:CC:34:B5:91:A9:C1:14:5C:83:37:2F:74:86:E1:E1:5B:BB:1A:9C:03:6B:FD:28:63:A7:98:94:2D:AA:34:59`

## Packages

| Package | Role |
| --- | --- |
| `com.koushikdutta.superuser` | Fake Superuser; embeds SDK `com.nasa.cook`, channel `jm107` |
| `com.goodsdk.superuser` | Earlier loader version (removed remotely 2025-02-21) |
| `com.master.apps` | JmApps, same signer |
| `com.master.gaganode`, `com.master.polkitu`, `com.master.wm` | Names used by the second-stage installer |
| `com.fb` | JMFactory factory test app |
| `com.unitvnet.tvod`, `com.world.youcinetv` | Pirate IPTV apps pushed with `JM-PR` affiliate channels |

## SDK details (fake Superuser 20.0)

- Entry: `com.sun.galaxy.lib.OceanInit`, loaded via `DexClassLoader` from `letu<version>.jar`
- AES key in config: `DE252F9AC7624D723212E7E70972134D`
- Endpoints: `https://dcsdkos.dc16888888.com/sdkbin`, `https://b.dcsdkos.dc16888888.com/reportcompbin`

## GagaNode

- Operator token (from `root_conf/default.toml`): `vixohwhyssejscxqd71576ef15c91ff3`
- Server: `gtxvdqvuweqs.com:5060`, satellite port `36060`, package id `67`, version `0.0.600`

## Files and properties on the device

- `/system/bin/ttyunos.sh`, `/system/bin/curl`, `/data/install-recovery.sh`
- `/data/local/shell/{install,ttyun,pushlocal,uninstall,wblist,push,pull,open,ota,macfilter}.sh`
- Marker directories `/data/local/install`, `/data/local/push`, `/data/local/uninstall`; files `/data/local/activate`, `/data/local/jmcount`
- `/data/gaganode/`, `/data/local/gaganode.tar.bz2`, `/data/local/polkitu_android_1`
- Properties: `sys.jm.ttyunos`, `persist.sys.jm.active.date`, `persist.sys.jm.count`, `txcz.product.*`
- Init service: `ttyunos` in `/vendor/etc/init/hw/init.rk3528.rc` (`user root`, `seclabel u:r:init:s0`)
- Hidden key codes in `PhoneWindowManager`: `66666` (disable trigger), `44444` / `55555` (open JMFactory)
