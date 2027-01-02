---
name: fix-desktop-anki
description: Use when Anki (the snap, anki-desktop) won't show a window / "doesn't start" on uzer-Latitude-5420 (Ubuntu 24.04, GNOME Shell 46, Wayland). Covers confirmed facts (it's the snap, launches via /snap/bin/anki-desktop, Wayland→xcb) and the cold-start symptom: on the FIRST (cold) launch the window takes ~60s AND then vanishes; warm launches are fine, which masks it. Working theory: cold QtWebEngine GPU init (empty shader cache + AppArmor-denied Vulkan probe retry loop) stalls first-paint then the GPU process death takes the window down. FIX APPLIED (pending cold-boot verification): --disable-gpu via a user launcher override. ALSO covers (RESOLVED) the separate font-too-small / Browse "Sort Field" column scaling issue — see font-scaling.md.
version: 1.2.0
allowed-tools: Bash, Read, Edit
---

# Anki "doesn't start" / no window (uzer-Latitude-5420)

Machine: Dell Latitude 5420, Ubuntu 24.04 LTS ("noble"), GNOME Shell 46,
Wayland session. See also **fix-desktop** (`~/.claude/skills/fix-desktop/`) for
the general log of small desktop fixes — this got its own skill because the
diagnosis is non-trivial and **not yet finished**.

> **Separate issue, RESOLVED (2027-01-02):** the Browse window **"Sort Field"
> column / UI font being too small** is a *different* problem from the
> no-window cold-start one below, with a different fix — see
> **[font-scaling.md](font-scaling.md)**. Short version: the Sort Field/Q/A
> column text is a per-note-type *Browser Appearance* (`bsize`) property, not
> the UI font, and doesn't follow "User interface size"; fix it per note type
> in the GUI or stamp all note types at once via a debug-console script. Qt
> env vars (`QT_SCALE_FACTOR`/`QT_FONT_DPI`) do NOT work on Anki — it
> overrides them from its own "User interface size" preference.

> **STATUS: FIX APPLIED, VERIFICATION PENDING (2027-01-02).** The symptom is
> **cold-start-only**: on the first launch after boot/long idle the window
> takes **~60s to appear and then vanishes on its own**; every warm launch
> afterward is fast and stable. This cold/warm split is a testing trap — once
> any instance has run, you literally cannot reproduce or disprove a fix by
> launching again (caches/GPU-shader cache are warm). Working root-cause theory:
> **cold QtWebEngine GPU init** — empty GPU/shader cache + the AppArmor-denied
> Vulkan probe (`/etc/vulkan/implicit_layer.d/`) retrying with timeouts — burns
> ~60s, and the GPU process then dying tears the window down. NOT a crash (no
> coredump). **Fix applied:** `--disable-gpu --disable-gpu-compositing` baked
> into a user launcher override (see "Fix" below). **Must be verified on the
> next real cold boot** — warm relaunches prove nothing. See "Resolution" and
> "Fix"; older investigation notes kept for history.
>
> CORRECTION to an earlier same-day note: do NOT call the Vulkan denial a pure
> "red herring." It fires on warm (successful) runs too, so on a warm run it is
> harmless — but on a COLD run it is the leading suspect for the retry-loop
> stall. The earlier "app is healthy, just slow, driver fix unnecessary"
> conclusion was drawn from WARM relaunches and was wrong about the cold case.

## Symptom

User clicks the GNOME desktop launcher for Anki → **no window appears after
~30s**, so they give up. Launching from a terminal eventually works.

## Resolution (2027-01-02)

Live re-investigation (uptime 64 days). **Read the cold/warm caveat first — it
is the whole story and it is a testing trap.**

### The cold/warm split (critical)
- The bug is **cold-start-only**. User's own description: on the **first** start
  the window takes **~50–60s** to appear and then **suddenly disappears**; after
  that, every launch is fast and normal. "1–5s is acceptable, 1min+ is not."
- **Warm relaunches cannot test the fix.** Once any instance has run, the snap
  mount + page cache + GPU/shader caches are warm and *every* launch is fast
  regardless of flags. During this session a warm `--disable-gpu` launch came up
  in ~1–5s and stayed up — but that proves nothing, because an unflagged warm
  launch does the same. Do not conclude anything from a warm run.

### Confirmed facts
- **Not a crash.** `coredumpctl list --since today` → no coredumps, no segfault,
  no Python traceback. The vanish is a clean teardown, not a SIGSEGV.
- **Single-instance handoff is real** (and a separate red herring for the
  *quick-exit* scopes, not the real bug): a 2nd `snap run anki-desktop` while
  one is running prints `Already running; reusing existing instance.`, returns
  in ~1s, raises the existing window. So re-clicking the launcher during the
  slow cold start does nothing visible (hands off + exits). Don't re-click.
- **No `videoDriver` key** in `prefs21.db` `_global` profile → Anki's own
  (non-web) renderer is on default. NOTE: that setting governs Anki's
  QOpenGLWidget path, which is DIFFERENT from the QtWebEngine GPU process the
  fix below targets.

### Working root-cause theory (cold path, UNVERIFIED)
Anki's main window *is* a QtWebEngine (embedded Chromium) view, so nothing
paints until Chromium's GPU/renderer processes are up. On a cold start the
GPU/shader caches are empty and the GPU process hits
`apparmor="DENIED" open /etc/vulkan/implicit_layer.d/` (comm `Chrome_InProcGp`)
— plausibly a GPU-init failure→retry/back-off loop that eats ~60s; the GPU
process then dying tears the just-composed window down (the "vanish"). On warm
runs the cache is populated and GPU init succeeds first try → fast + stable,
which is why the denial looks harmless on warm runs.
Cold GPU/shader caches live in `~/snap/anki-desktop/common/.cache/`
(`qtshadercache-…`, `mesa_shader_cache`(+`_db`), `Anki/qtpipelinecache-…`).

### Why only Anki, not other Qt/Chromium apps
Firefox/Thunderbird are also snaps but run all day → always warm. Obsidian
(Electron) and IntelliJ (JVM) map an OS window shell / splash immediately, then
fill content; Anki has no native window to show first — the window *is* the
webview, so it waits on full Chromium GPU bring-up. Anki is launched rarely →
always cold. That combination (webview-only UI × rarely-launched/cold ×
silent single-instance handoff) is what makes it uniquely visible here.

## Fix (applied 2027-01-02, pending cold-boot verification)

Disable the QtWebEngine GPU path so the cold GPU-init loop never runs. Applied
as a **user launcher override** (survives snap refresh; the snapd-generated file
in `/var/lib/snapd/desktop/applications/` would be regenerated):

`~/.local/share/applications/anki-desktop_anki-desktop.desktop` — copy of the
snap's .desktop with the Exec line changed to:
```
Exec=env "QTWEBENGINE_CHROMIUM_FLAGS=--disable-gpu --disable-gpu-compositing" /snap/bin/anki-desktop %f
```
`desktop-file-validate` passes; `~/.local/share/applications` takes precedence
over the snapd dir for the same desktop-file ID.

**Verify on the next REAL cold boot (not a warm relaunch):**
```bash
# after clicking the icon on first boot, confirm the flag reached the process:
pid=$(pgrep -u "$USER" -x python3 | while read p; do tr '\0' ' ' </proc/$p/cmdline 2>/dev/null | grep -q desktop/65/bin/anki && echo $p; done | head -1)
tr '\0' '\n' < /proc/$pid/environ | grep QTWEBENGINE   # expect the --disable-gpu value
# success criterion: window appears in a few seconds AND stays (no ~60s, no vanish)
```
**Rollback:** `rm ~/.local/share/applications/anki-desktop_anki-desktop.desktop`.

If cold start is still slow/vanishing after this, next levers: Anki Tools →
Preferences → Appearance → Video driver → **Software** (the non-web path), and
investigating the Vulkan AppArmor denial (`snap connections anki-desktop`,
missing `/etc/vulkan/implicit_layer.d/` access).

> **GUI location confirmed (2027-01-02):** the Video driver setting is at
> **Tools → Preferences → Appearance → General → "Video driver"**, a dropdown
> with exactly three options: **`OpenGL (default)`**, **`Vulkan`**,
> **`Software`**. Currently on the default (OpenGL). If the cold-start vanish
> recurs, try switching to **Software** here first (simplest, sidesteps
> GPU/Vulkan init entirely) — it's the GUI equivalent of / complement to the
> `--disable-gpu` launcher flag. Note this drives Anki's own QOpenGLWidget
> path, which is *distinct* from the QtWebEngine GPU process the launcher flag
> targets — so the two are worth trying independently.

### Quick confirm commands
```bash
coredumpctl list --since today | grep -i anki   # expect none → not a crash
ps -o pid,etime,cmd -C python3 | grep -i anki    # instance alive + for how long
wmctrl -l | grep -i anki                         # did a window map
# 2nd launch while running prints "Already running; reusing existing instance."
# NOTE: to safely kill anki, match via /proc cmdline of python3 PIDs — do NOT
# `pkill -f '…/bin/anki'`: that pattern is in pkill's OWN cmdline → it suicides.
```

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
