---
name: library-create-yt-summary
description: Summarize a YouTube video and save it as a markdown note in the user's YouTube library (~/notes/Zdrowko/sources/yt/<Channel>/). Use when the user wants a YouTube video summarized AND filed into the library, or says "add to the library", "library summary", "save this yt summary". For a throwaway in-chat summary only, use the youtube-summarize skill instead.
version: 1.0.0
allowed-tools: Bash, Read, Write, Edit
---

# Create a YouTube summary note in the library

Turns a YouTube URL into a markdown note saved under the user's library, one
file per video, following the library's naming and layout conventions.

## Library layout

```
~/notes/Zdrowko/sources/yt/<Channel>/<PascalCaseVideoTitle>.md
```

- `<Channel>` — the channel name as it appears / is used for the header prefix
  (e.g. `NutritionFacts.org`). Create the directory if it doesn't exist.
- `<PascalCaseVideoTitle>` — the video title with punctuation stripped and each
  word capitalized, concatenated (no spaces). Examples from the library:
  - "The Best Foods for Migraine Treatment: Cinnamon, Flaxseeds, and Ginger"
    → `TheBestFoodsForMigraineTreatmentCinnamonFlaxseedsAndGinger.md`
  - "Striking with the Root: Turmeric Curcumin and Ulcerative Colitis"
    → `StrikingWithTheRootTurmericCurcuminAndUlcerativeColitis.md`
- If the target file already exists, read it and fill in / update rather than
  clobbering it (the user may have pre-seeded it with tags and reference links).

## Workflow

### 1. Get the transcript

Reuse the **youtube-summarize** skill's transcript steps (yt-dlp → VTT →
cleaned plain text). Also capture the video title and channel:

```bash
~/.local/bin/yt-dlp --skip-download \
  --print "%(title)s | %(channel)s | %(duration_string)s" "<URL>"
```

If no English subtitles exist, fetch whatever language is available (drop
`--sub-lang en`) and note which language it is — this also decides the summary
language (see step 3).

### 2. Derive the filename and path

- Channel folder: `~/notes/Zdrowko/sources/yt/<Channel>/`
- Filename: PascalCase of the video title (strip `:,.!?'"()[]` and `&`→`And`
  where it reads naturally), `.md` extension.

### 3. Write the note

**Language: match the video.** An English video gets an English summary; a
Polish video gets a Polish summary; etc. (This is the main difference from a
quick in-chat summary, which may be in the user's chat language.)

File structure:

```markdown
## [<Channel>: <Full Video Title>](<URL>)
- #tag1, #tag2, #tag3

### Summary
- <bulleted summary points, tailored in length to the video>
```

- **First header** is always a single `##` markdown link:
  `## [<Channel>: <Full Video Title>](<URL>)` — note the `Channel: Title`
  form, and keep the full human-readable title (with its punctuation) here,
  even though the filename is PascalCase.
- **Tags line** (optional but conventional): a `- #tag, #tag, …` line of short
  topic hashtags in the video's language, right under the header.
- **### Summary** section with the bulleted summary. Use `**bold**` lead-ins
  for distinct points/studies where it helps (see existing library files).
- Omit sections that don't apply; keep extra `### Papers` / `### Notes`
  sections only if the user asks or the file already has them.

### 4. Clean up temp files and report

Remove the yt-dlp temp files (as in youtube-summarize), then tell the user the
path written and show the header line.

## Notes

- yt-dlp binary: `~/.local/bin/yt-dlp`
- Subtitles are preferred over audio transcription (faster, no model needed).
- If the file already exists with a tags line and/or `### Papers`, insert the
  `### Summary` content in place and leave the user's reference links intact.
- This library is under the `Zdrowko` note vault (a git repo). Do NOT commit
  unless the user asks — and if they do, `cd` into `~/notes/Zdrowko` first.
