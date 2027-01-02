# Anki UI / Sort Field font too small — RESOLVED (2027-01-02)

Separate from the cold-start/no-window problem in `SKILL.md`. This is the
**font sizing** issue: the Browse window's **Sort Field** column (and the
Question/Answer columns) rendered tiny relative to the rest of the UI on
uzer-Latitude-5420 (2560×1440 panel).

## The two-layer mental model (this is the whole confusion)

Anki has **two independent font/scale systems**, and they do NOT overlap:

1. **The UI (native Qt widgets + web views)** — menu bar, sidebar, deck
   list, study/review screen, editor pane, and the Browse table's *frame*
   (column headers, row height). Scaled by:
   - **Tools → Preferences → Appearance → "User interface size"** (the
     canonical, persistent lever — stored in the Anki profile).
   - `ANKI_WEBSCALE` env var → web views only (deck list, study screen,
     editor), leaves the menu bar alone.
   - NOT scalable by `QT_SCALE_FACTOR` / `QT_FONT_DPI` env vars — **Anki
     overrides these at startup** from the stored "User interface size"
     value (default 100%), so the env vars are silently ignored. (Verified:
     `QT_SCALE_FACTOR=1.4` and `=3` in the launcher had zero effect.) This
     is the key difference from digiKam, where `QT_FONT_DPI` DOES work
     (see `install-software-digikam` skill).

2. **The Browse table's TEXT content** (Sort Field / Question / Answer
   column cell text) — this is **NOT the UI font at all**. It's a
   **per-note-type, per-card-template property** called *Browser
   Appearance* (`bfont` / `bsize` on each template). It does **not** follow
   "User interface size". This is *by design* upstream, not a bug — which is
   exactly why it looks tiny next to everything else after you scale the UI.

## Why this is unintuitive (user's words, confirmed)

Scaling "User interface size" up makes the whole app bigger **except** the
Sort Field text, because that text lives in system #2. So the user first
overshot by scaling the entire UI (system #1) to compensate — but that was
the wrong knob and bloated everything else. The correct, targeted fix is
system #2. **After fixing the Sort Field via Browser Appearance, the
whole-UI scale-up is no longer needed** and can be dialed back toward
default if desired (user noted: "now there's no need to scale up the whole
interface").

## The fix (per note type, built-in, study-safe)

In **Browse**: select a card of the note type → top of editor pane click
**`Cards…`** → bottom-left **`More ▾`** → **`Browser Appearance…`** → set
**Browser Font** + **Font Size** (16–20 worked well here) → OK → Save.

- **Scope:** affects ONLY the Browse table columns for **that one note
  type + that one card template**. Multi-template note types (e.g. "Basic
  (and reversed card)") need it set on each template.
- **Does NOT affect anything else** — confirmed: not the study/review card
  presentation (that's the template **Styling** `.card { }` CSS), not the
  deck list/overview, not the editor pane. Purely cosmetic for the browse
  list.

## All note types at once (the tedium-killer)

Browser Appearance is per-note-type-per-template, so doing every type by
hand is tedious. To stamp one size across **all** note types and templates,
open Anki's debug console on the **main window** (`Ctrl+Shift+;`), paste,
run with `Ctrl+Return`:

```python
SIZE = 16   # px
for nt in mw.col.models.all():
    for tmpl in nt["tmpls"]:
        tmpl["bsize"] = SIZE
        # tmpl["bfont"] = "Arial"   # optional: also force family
    mw.col.models.update_dict(nt)
mw.col.save()
print("updated", len(mw.col.models.all()), "note types")
```

Reopen Browse to see it. This writes the same `bsize` the GUI sets — the
supported mechanism, so it survives Anki updates (unlike the add-on below).

## Add-on alternative (GUI, no code, but fragile)

**Browser Font Size** add-on, code **`471648568`** (Tools → Add-ons → Get
Add-ons). Overrides Sort Field/Q/A font for all note types at once, but it
monkey-patches an internal class (`aqt.browser.table.model.DataModel`) per
its own page, so an Anki update can silently break it. Prefer the debug
script.

## Upstream status (checked 2027-01-02)

The "browser column font doesn't follow UI scale" behavior is **by design**,
not a tracked bug. Closest open item is a low-traction feature request,
[ankitects/anki#5354](https://github.com/ankitects/anki/issues/5354) ("font
size should respect system font size") — 0 reactions/comments. A forkable,
possibly-upstreamable change would be: make `bsize == 0` (the default)
columns honor the UI scale, keeping explicit per-type sizes as an opt-out.
Forking Anki just for this is **not worth it** (Rust+TS+Python build,
frequent releases) vs. the debug-console script.

## Related idea parked: de-snap Anki

The cold-start bug in `SKILL.md` is theorized Snap-specific (AppArmor-denied
Vulkan probe + confined QtWebEngine GPU init). Moving off the snap to the
official Linux build (run from `~/progs` like digiKam) would likely kill the
cold start AND make env vars behave normally AND make any patch/fork
buildable. Not yet done — tracked as a future task, see `SKILL.md`.
