---
name: fix-desktop-anki
description: Use when Anki (the snap, anki-desktop) won't show a window / "doesn't start" on uzer-Latitude-5420 (Ubuntu 24.04, GNOME Shell 46, Wayland). Covers the confirmed facts (it's the snap, launches via /snap/bin/anki-desktop, falls back Wayland→xcb) and the leading hypothesis for the no-window-on-cold-start symptom (slow QtWebEngine/GPU first-paint, Vulkan AppArmor denial). STATUS: investigation only, fix NOT yet confirmed.
version: 0.1.0
allowed-tools: Bash, Read, Edit
---

# Anki "doesn't start" / no window (uzer-Latitude-5420)

Machine: Dell Latitude 5420, Ubuntu 24.04 LTS ("noble"), GNOME Shell 46,
Wayland session. See also **fix-desktop** (`~/.claude/skills/fix-desktop/`) for
the general log of small desktop fixes — this got its own skill because the
diagnosis is non-trivial and **not yet finished**.

> **STATUS: OPEN.** Root cause is a strong hypothesis, not confirmed. No fix
> has been applied or verified. "We will get back to this later." Do not
> present the fix below as proven.

## Symptom

User clicks the GNOME desktop launcher for Anki → **no window appears after
~30s**, so they give up. Launching from a terminal eventually works.

## Install facts (confirmed)

- Installed as a **snap**, not a deb/flatpak: `anki-desktop 25.09.2`, rev `65`,
  publisher `aoilinux`, tracking `latest/stable`.
- There is **no `anki` binary in PATH** — `anki` → "command not found".
  Launch commands:
  - Snap run: `snap run anki-desktop`
  - Launcher Exec: `/snap/bin/anki-desktop %f`
    (`/var/lib/snapd/desktop/applications/anki-desktop_anki-desktop.desktop`) —
    i.e. the launcher uses the **same path** as a terminal launch, so the
    invocation itself is not the problem.
- Data dir: `~/snap/anki-desktop/common/` (single-location data layout).
  Profile: `~/snap/anki-desktop/common/User 1/` (`collection.anki2`, `backups/`,
  `collection.media/`). Prefs DB: `~/snap/anki-desktop/common/prefs21.db`.
- `~/snap/anki-desktop/common/logs/` exists but was **empty**.

## What the investigation found (2026-12-17)

Two launches happened in the journal (`journalctl --since today | grep -i anki`):

1. **15:44:30** — PID 2725085 (`python3 .../bin/anki`) = the user's **launcher
   attempt**. Backend started, collection opened (prefs21.db + collection.anki2
   written at 15:44), QtWebEngine processes spawned. Scope ended at **15:44:54**:
   `snap.anki-desktop...scope: Consumed 2.445s CPU time.` → only ~2.4s CPU over
   ~24s wall = **mostly idle/waiting, not a crash**. No segfault, no Python
   traceback. Window never shown within the user's 30s.
2. **15:45:37** — PID 2725674 = a **terminal launch** (`snap run anki-desktop`
   with `QT_LOGGING_RULES="qt.qpa.*=true"`). This one **succeeded**: created
   `MainWindowWindow`, XCB_MAP_NOTIFY, composed/flushed at 2494x1371.
   `wmctrl -l` showed `User 1 - Anki`. Likely faster because launch #1 had
   already warmed the snap mount/caches.

### Key log signals
- Wayland→xcb fallback is **expected/benign**:
  `Wayland support is disabled by default due to bugs ... force with ANKI_WAYLAND=1`.
  Platform plugin used: **xcb** (X11/XWayland). Not the problem.
- `Qt: Session management error: Could not open network socket` — harmless,
  common for snap/Qt apps.
- **Leading suspect (appears in BOTH launches):**
  ```
  apparmor="DENIED" operation="open" class="file"
  profile="snap.anki-desktop.anki-desktop"
  name="/etc/vulkan/implicit_layer.d/" comm="Chrome_InProcGp"
  ```
  QtWebEngine's GPU process blocked while enumerating Vulkan drivers/layers —
  can stall first-paint on a cold start.
- Also seen on the successful run (did NOT block it): `apparmor DENIED` for
  `/etc/` (open) and `ptrace` (peer unconfined).

## Leading hypothesis (UNCONFIRMED)

Anki does start; the backend + web server (`aqt.mediasrv: Serving on
http://127.0.0.1:<port>`) come up fine. The **GUI first-paint is slow on a cold
launch** (snap mount + QtWebEngine GPU init, possibly stalled by the Vulkan
AppArmor denial), slow enough to exceed ~30s on a box with long uptime (booted
2026-10-30). Warm launches are fast.

## Candidate fixes (NOT yet tried / verified)

1. **Switch Anki's video driver to Software.** In the GUI: Tools → Preferences
   → Appearance → Video driver → **Software**, restart. Sidesteps GPU/Vulkan
   init. Can likely also be set directly in the profile/`prefs21.db` without the
   GUI (not yet worked out — verify the exact key/table before editing).
2. Just wait longer on cold start (~45–60s) — confirms it's slowness not failure.
3. Investigate the Vulkan AppArmor denial — is `/etc/vulkan/implicit_layer.d/`
   missing from the snap's interface connections? Check `snap connections
   anki-desktop`. (Unverified relevance.)

## Reproduce / diagnose commands

```bash
# verbose terminal launch (what surfaced the logs)
QT_LOGGING_RULES="qt.qpa.*=true" snap run anki-desktop 2>&1 | tee /tmp/anki.log

# journal for a given attempt
journalctl --since today | grep -iE 'anki'

# confirm window + process
ps aux | grep '[b]in/anki'
wmctrl -l | grep -i anki
```

## Next steps when we return

- Reproduce a true **cold** start (reboot or `snap stop`/long idle) and time to
  first window to confirm the slowness hypothesis.
- Try candidate fix #1 (software video driver) and verify cold-start window
  appears within a reasonable time.
- If confirmed, bump this skill to 1.0.0 and record the fix as applied.
