---
name: library-find-doi-from-screenshot
description: Read a screenshot of a scientific paper's title page (or a video frame showing one), identify the paper, resolve its DOI, format it as a markdown link, copy it to the clipboard, and delete the screenshot. Use when the user asks to "check the last screenshot and give me the link to the paper", "next one", or otherwise wants DOI links extracted from screenshots of papers (typically in ~/Pictures/Screenshots).
version: 1.0.0
allowed-tools: Bash, Read, WebSearch
---

# Find a paper's DOI from a screenshot

Workflow for turning a screenshot of a paper's first page into a clean,
copy-pasteable markdown DOI link — one screenshot at a time, oldest-first
intent but driven by the user saying "next".

Screenshots live in `~/Pictures/Screenshots` (GNOME default on this machine).

## Steps per screenshot

1. **Find the newest screenshot:**
   ```bash
   ls -t ~/Pictures/Screenshots | head -1
   ```
   (The user works through a batch; each "next" targets the current newest,
   because earlier ones get deleted as they're processed — see step 5.)

2. **Read it** with the Read tool. Extract: title, authors, journal, year,
   and the DOI if printed on the page. Title pages often print the DOI
   (e.g. `DOI: 10.1002/ptr.6721`, or `https://doi.org/...`). Screenshots are
   sometimes video frames (YouTube papers walkthroughs) with subtitle text
   overlaid — ignore the subtitles.

3. **Resolve the DOI:**
   - If the DOI is clearly printed and legible, use it directly.
   - If it is NOT printed, or is blurry/ambiguous, confirm it with WebSearch
     (query: authors + title + journal + year + "doi"). Always verify rather
     than guess a DOI from the journal's pattern.

4. **Format as a markdown link and copy to clipboard.** This machine is
   Wayland, so use `wl-copy` (NOT xclip, which isn't installed):
   ```bash
   printf '%s' '<markdown link>' | wl-copy
   ```
   Use `printf '%s'` (not `echo`) so no trailing newline is added.

   DOIs can contain parentheses (e.g. `10.1016/0378-8741(90)90037-T`) — keep
   them as-is inside the URL; they work fine in `https://doi.org/...` links.

5. **Delete the screenshot** once the link is copied (combine with the copy
   in one command so it only deletes after a successful copy):
   ```bash
   printf '%s' '<link>' | wl-copy && rm -v "<screenshot path>"
   ```

6. **Report** the formatted link back to the user in a fenced code block so
   the terminal shows the raw markdown (not a rendered link). If it's an
   editorial/review rather than an original study, note that.

## Link format

The format has evolved by user preference — **ask once / honor the latest
request**, and keep using it for subsequent screenshots in the session. Known
variants the user has asked for:

- Plain: `[Title](https://doi.org/DOI)`
- Author + year inside the link text: `[Author et al., year, Title](https://doi.org/DOI)`
- Year-first, semicolon-separated: `[year,Author; Title](https://doi.org/DOI)`

The current preferred format (most recent) is:

```
[year,Author; Title](https://doi.org/DOI)
```

where Author is the first author's surname only. When unsure which format,
use the most recent one and mention it.

## Notes

- Output the raw markdown in a code block when showing it — otherwise the
  terminal renders it as a clickable link and the user can't copy the source.
- Keep DOI links as `https://doi.org/<doi>`.
