---
name: manage-android-phone
description: Use when connecting to, or running ADB commands against, any of the user's Android phones over WiFi (wireless ADB / Android 11+ Wireless Debugging) from the Ubuntu laptop. Holds the registry of known devices (IPs, model, pairing state), the connect workflow, and a per-phone operations log. Covers the Samsung Galaxy (192.168.1.22) and Redmi A5 (192.168.1.20 or .5, often needs re-pair via screenshots). Use when asked to "connect to my phone / Samsung / Redmi", get an adb shell, push/pull files, or manage settings on a phone.
version: 1.1.0
allowed-tools: Bash, Read, Edit
---

# Manage Android phones over wireless ADB

Registry + connect workflow for the user's Android phones, all managed over
**WiFi** from the Ubuntu laptop (no USB needed day-to-day). The phones live on
the home network (`192.168.1.x`, Orange Funbox 3 router, SSID
`Orange_Swiatlowod_D570`).

There is also a per-project copy of the Samsung notes at
`~/challenges/phone/CLAUDE.md` — this skill is the cross-device registry.

## Device registry

| Phone        | IP             | Model code   | ADB serial / GUID                 | Pairing | Notes |
|--------------|----------------|--------------|-----------------------------------|---------|-------|
| Samsung Galaxy | `192.168.1.22` | RF8M92F186R (serial) | `adb-RF8M92F186R-zZ81nD`   | done    | Debug port usually in `37000-37100`. See auto_time fix below. |
| Redmi A5     | `192.168.1.20` **or** `192.168.1.5` (DHCP, varies) | `25028RN03Y` | `adb-863d005830483132385113b98e228c-3ZHMew` | **unreliable — keeps dropping, usually needs re-pair** | Debug port seen at `40387`, `44303`; scan `30000-45000`. **Loses pairing often → use screenshots, see below.** Try both IPs. |

Both phones are **already paired** — you only ever need to rediscover the
current debug port and `adb connect`. Re-pair only if connect fails with an
auth error (see "Re-pairing" below).

> **Redmi A5 exception:** this phone keeps **losing its debugging pairing**
> (and its DHCP IP drifts between `192.168.1.20` and `192.168.1.5`). In most
> sessions you will need to **re-pair**, not just reconnect. Do **not** blindly
> port-scan — the user drops fresh screenshots of the Wireless Debugging
> screen in `~/syncdevices/RedmiA5/Screenshots/`. Read the two latest first:
> the main screen shows `IP:debug-port`, the "Pair with device" dialog shows
> the 6-digit code + `IP:pairing-port`. Use those to `adb pair` then
> `adb connect` directly (instant, no scan). See "Re-pairing" below.

## How wireless debugging works (Android 11+)

Two separate ports:
- **Pairing port** — one-time, shown only in the "Pair with device" dialog.
  Used once per pairing with `adb pair`.
- **Debug port** — the stable-for-the-session port you `adb connect` to. It
  **changes every time Wireless Debugging is toggled** (or the phone reboots),
  so it must be rediscovered each session by port-scanning.

## Connect (device already paired — the normal case)

Use the helper script with the phone's IP:

```bash
bash ~/.claude/skills/manage-android-phone/connect-phone.sh 192.168.1.22   # Samsung
bash ~/.claude/skills/manage-android-phone/connect-phone.sh 192.168.1.20   # Redmi A5
```

It scans for the open debug port, connects, and prints the full
`IP:PORT` serial to use with `-s`. Then:

```bash
adb -s 192.168.1.20:<port> shell
```

The scan default range is `30000-45000`. Narrow it for speed with extra args:
`connect-phone.sh <ip> <range_start> <range_end>`.

> Ask the user before launching a wide port scan if they'd rather give you the
> exact debug port from the phone's Wireless Debugging screen (shown as
> "IP address & Port" under the main toggle) — a single known port is instant.

## Re-pairing (only if connect fails with an auth/key error)

1. On the phone: **Settings → Developer options → Wireless debugging →
   Pair device with pairing code**.
2. The dialog shows a 6-digit code and an `IP:pairing-port`. A screenshot of
   this dialog (and of the main Wireless Debugging screen, which shows
   `IP:debug-port`) is usually dropped in the phone's Screenshots sync folder,
   e.g. `~/syncdevices/RedmiA5/Screenshots/` — **read the two latest** to get
   the pairing code, pairing port **and** debug port. Note the IP may be `.5`
   not `.20`.
3. Pair, then connect straight to the debug port from the screenshot (no scan):
   ```bash
   adb pair <ip>:<pairing-port> <6-digit-code>
   adb connect <ip>:<debug-port>
   ```

## Known issues / fixes

- **Samsung — WiFi "no internet" warning**: caused by `auto_time` disabled →
  clock drifted far behind → TLS chain validation fails on the HTTPS captive
  portal probe. Fix:
  ```bash
  adb -s 192.168.1.22:<port> shell settings put global auto_time 1
  ```

## Operations log — Redmi A5 (`25028RN03Y`)

Running record of changes made on this phone, so work can continue across
sessions (especially since it keeps losing its pairing). Add new entries at the
top.

**Device facts:** Android 15, build `A15.0.13.0.VGWEUXM` (Global), SoC Unisoc
`UMS9230E` / platform `ums9230` (T7250). **Bootloader LOCKED** (verifiedboot
green, flash.locked=1) and **not rootable in practice** — Xiaomi gives no
official unlock for Redmi A-series Unisoc phones, and Unisoc custom-dev support
is thin. Use non-root ADB debloat (`pm disable-user` / `pm uninstall --user 0`).

### 2026-12-25 — Fix Lawnchair drawer after beta auto-update

After `app.lawnchair.play` auto-updated to **16 Beta 1** (14:09), the app drawer
went transparent and its top search bar disappeared. Beta update **reset two
prefs** (not caused by debloat). Fixed via Lawnchair Settings (driven over ADB):
- **App drawer → Style → Background opacity** had reset to 50% → set to **100%**.
- **App drawer → Search bar settings → (App drawer tab) → Show search bar** was
  **off** → turned **on**. (Search algorithm = "Global search (on-device)", so it
  does not depend on the removed Google search apps.)
Lawnchair settings activity: `app.lawnchair.play/app.lawnchair.ui.preferences.PreferenceActivity`.

### 2026-12-25 — Debloat round 3: trim Google apps (uninstall for user 0)

User wanted only Maps, Gmail, YouTube + Chrome kept from Google. Default
browser is actually **Firefox** (`org.mozilla.firefox`); default SMS = Fossify
Messages; default launcher = Lawnchair — all verified via `cmd role
get-role-holders` before removing. Removed 14:
```
apps.assistant  apps.docs       apps.magazines  apps.messaging
apps.nbu.files  apps.photosgo   apps.safetyhub  apps.searchlite
apps.subscriptions.red  apps.tachyon  apps.wellbeing
apps.youtube.music  calendar    videos
```
(all prefixed `com.google.android.`). **Kept:** maps, gm, youtube, +
`com.android.chrome`. Also later removed two orphan RRO overlays left behind by
round 1 (`com.miui.player.overlay`, `com.miui.videoplayer.overlay`). All debloat
+ auto-update changes **verified to survive a reboot**. (Reboot also made the
phone noticeably faster to boot; pairing happened to survive this reboot and a
direct `adb connect` to the new debug port worked without re-pairing.) **Did NOT touch Google framework** (gms, gsf, webview,
inputmethod.latin=Gboard, tts, packageinstaller, permissioncontroller,
providers.media.module, networkstack*, cellbroadcast*, photopicker, go.documentsui,
appsearch, talkback, feedback, restore, all overlays/mainline modules).

### 2026-12-25 — Debloat round 2 (uninstall for user 0)

Removed per user pick: `com.google.android.safetycore`, `com.xiaomi.scanner`,
`com.miui.qr`, `com.miui.theme.lite`, and the **Facebook stubs**
`com.facebook.appmanager/.services/.system` (no shared uid with Messenger;
`com.facebook.orca` stays installed + working). Offered + declined: the
"Google apps you skip" set (Gmail/News/One/Files/Google Go/Wellbeing/Safety).

### 2026-12-25 — Debloat round 1 (uninstall for user 0)

Removed 8 Xiaomi apps per user pick (reversible: `cmd package install-existing <pkg>`):
```
com.miui.analytics.go  com.mi.globalminusscreen  com.miui.player
com.miui.videoplayer   com.xiaomi.midrop         com.xiaomi.glgm
com.miui.cleaner.go    com.miui.bugreport
```
**Left alone (platform/radio/factory — do NOT remove):** all `com.sprd.*`,
`com.spreadtrum.*` (incl. `.ims`=VoLTE, `.sgps`=GPS), `com.unisoc.*`,
`com.huaqin.*`, `com.miui.global.packageinstaller`, biometric
(`com.tencent.soter.soterserver`, `org.ifaa.aidl.manager`). **Not removed this
round** (offered, declined): Facebook stubs (`com.facebook.appmanager/.services/
.system`), `com.go.browser`, `com.gogo.launcher` (active launcher — has Lawnchair
as alt but risky).

### 2026-12-25 — Disable all auto-updates

**Goal:** stop apps auto-updating. User believed Play auto-update was already
off; investigation showed it was **not** — two independent updaters were active.

**1. Google Play Store** — `com.android.vending` had auto-updated ~39 apps
across Dec 2026 (found via `dumpsys package | grep lastUpdateTime` + matching
installer with `pm list packages -i`). Cause: Play → profile avatar → Settings →
**Network preferences → Auto-update apps** was set to *"Update with limited
amount of mobile data"*. **Changed to "Don't auto-update apps"** (via UI, driven
with `input tap` + `screencap` — no root, finsky.xml not readable). ✅ confirmed
on screen.

**2. Xiaomi system updater** — `com.xiaomi.discover` silently updated 4 MIUI
apps the same day. GetApps had never been opened/agreed, so there was no in-app
toggle governing it. Per user choice, **disabled 4 packages via ADB** (all
confirmed `disabled-user`):

```bash
S=<ip>:<port>
for p in com.xiaomi.discover com.xiaomi.mipicks com.miui.msa.global com.miui.android.fashiongallery; do
  adb -s $S shell pm disable-user --user 0 "$p"; done
# verify:  adb -s $S shell pm list packages -d | grep -iE "discover|mipicks|msa.global|fashiongallery"
```

- `com.xiaomi.discover` = the updater · `com.xiaomi.mipicks` = GetApps store ·
  `com.miui.msa.global` = ad framework · `com.miui.android.fashiongallery` =
  lock-screen wallpaper-carousel ads.

**Revert any of these:** `adb -s $S shell pm enable <package>`.

**If updates recur anyway (verify next session):** re-check
`dumpsys package <pkg> | grep lastUpdateTime` for dates *after* 2026-12-25.
- If a Play app updated → the Play toggle got reset (known to reset on Play
  Store self-update / account re-sync); re-apply step 1, and consider also
  disabling per-app auto-update on the specific apps.
- If a Xiaomi app updated → the `disable-user` didn't stick (possible on a MIUI
  OTA); re-apply step 2. GetApps-terms route is the fallback (opts into Xiaomi
  data collection) — only if ADB disable keeps failing.

## Adding a new phone

1. On the phone, enable **Developer options → Wireless debugging**, tap
   **Pair device with pairing code**, pair with `adb pair`.
2. Grab the device's IP (same dialog, or `adb -s <serial> shell ip route`).
3. Add a row to the **Device registry** table above (IP, model code from
   `getprop ro.product.model`, GUID from the `adb pair` output, seen debug
   port range).
