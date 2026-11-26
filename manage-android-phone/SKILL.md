---
name: manage-android-phone
description: Use when connecting to, or running ADB commands against, any of the user's Android phones over WiFi (wireless ADB / Android 11+ Wireless Debugging) from the Ubuntu laptop. Holds the registry of known devices (IPs, model, pairing state) and the connect workflow. Covers the Samsung Galaxy (192.168.1.22) and Redmi A5 (192.168.1.20). Use when asked to "connect to my phone / Samsung / Redmi", get an adb shell, push/pull files, or manage settings on a phone.
version: 1.0.0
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
| Redmi A5     | `192.168.1.20` | `25028RN03Y` | `adb-863d005830483132385113b98e228c-3ZHMew` | done | Debug port seen at `40387`; scan `30000-45000`. |

Both phones are **already paired** — you only ever need to rediscover the
current debug port and `adb connect`. Re-pair only if connect fails with an
auth error (see "Re-pairing" below).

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
   this dialog may be dropped in the phone's Screenshots sync folder, e.g.
   `~/syncdevices/RedmiA5/Screenshots/` — read the latest to get the values.
3. Pair:
   ```bash
   adb pair 192.168.1.20:<pairing-port> <6-digit-code>
   ```
4. Then run `connect-phone.sh` as above.

## Known issues / fixes

- **Samsung — WiFi "no internet" warning**: caused by `auto_time` disabled →
  clock drifted far behind → TLS chain validation fails on the HTTPS captive
  portal probe. Fix:
  ```bash
  adb -s 192.168.1.22:<port> shell settings put global auto_time 1
  ```

## Adding a new phone

1. On the phone, enable **Developer options → Wireless debugging**, tap
   **Pair device with pairing code**, pair with `adb pair`.
2. Grab the device's IP (same dialog, or `adb -s <serial> shell ip route`).
3. Add a row to the **Device registry** table above (IP, model code from
   `getprop ro.product.model`, GUID from the `adb pair` output, seen debug
   port range).
