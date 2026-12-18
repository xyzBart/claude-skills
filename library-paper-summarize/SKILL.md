---
name: library-paper-summarize
description: Read a scientific paper PDF from the personal paper library and write a structured markdown summary note next to it under ~/notes/Zdrowko/sources/papers/. Use when asked to summarize/podsumować a paper from the library, "make a summary of this paper", or "zrób podsumowanie badania". For filing a freshly downloaded PDF into the library (rename + metadata) use library-paper-save instead.
version: 1.0.0
allowed-tools: Bash, Read, Write, Edit, AskUserQuestion
---

# Summarize a library paper into a markdown note

Takes a paper PDF that already lives in the library (`~/library/papers/...`),
reads it, and writes a structured markdown summary note into the notes vault,
mirroring the PDF's path and filename.

## Where things live

- **PDF source:** `~/library/papers/<category>/<...>/<name>.pdf`
- **Summary note:** `~/notes/Zdrowko/sources/papers/<category>/<...>/<name>.md`

The summary **mirrors the PDF's path and filename exactly** — same category
sub-path, same basename, only `.pdf` → `.md`. Example:
`~/library/papers/med/microbiota/2010Roberts….pdf`
→ `~/notes/Zdrowko/sources/papers/med/microbiota/2010Roberts….md`

Create intermediate directories with `mkdir -p` first.

## Workflow

1. **Locate the PDF.** Usually the user points at a library directory or a
   specific file. If a directory has one PDF, use it; if several, list them and
   ask which (AskUserQuestion). Confirm it's a real PDF (`file "$SRC"` says
   `PDF document`).

2. **Read the paper.** Read it with the Read tool (PDF pages) — at least enough
   to extract: exact title, full author list (in order, with diacritics),
   journal + year + volume/pages, DOI, and the substance (aim, methods, results,
   conclusions). For a typical article read the first several pages; don't skip
   the methods — anatomical/sample details matter (see below).

3. **Build the target path** (mirror the PDF, `.md` extension) and `mkdir -p`
   its directory.

4. **Write the note** using the structure below.

5. **Report** the final note path and note which category it landed in.

## Note structure

```markdown
# <exact paper title, in the paper's ORIGINAL language — usually English>

- **Źródło (DOI):** [<10.xxxx/...>](https://doi.org/<10.xxxx/...>)
- **Plik na dysku:** [file://<absolute-path-to-pdf>](file://<absolute-path-to-pdf>)
- **Autorzy:** <full list, in order, with diacritics>
- **Czasopismo:** <Journal year;vol:pages>
- **Temat:** <one-line what-it's-about, in Polish>

---

## Cel
## Metody
## Wyniki
## Wnioski

---

## Uwagi / ograniczenia
```

### Language

- **The H1 title stays in the paper's original language** (verbatim, so it
  matches the real article title — do not translate it).
- **Everything else is in Polish** (user's note language) unless the user asks
  otherwise.

### The metadata block (lines before the first `---`)

- Make each metadata line a **Markdown bullet** (`- **Label:** value`). A plain
  run of lines gets merged into one paragraph by the md preview; bullets keep
  them separate.
- **DOI** as a real link to `https://doi.org/<doi>`.
- **`file://` link** to the PDF on disk, using its absolute path. Both the link
  text and target are the `file://…` URL so it's clickable and self-documenting.

### Body sections

- `## Cel`, `## Metody`, `## Wyniki`, `## Wnioski` — standard; follow the
  project convention in `~/notes/Zdrowko/CLAUDE.md`.
- In **Metody**, capture concrete details that are easy to misread later:
  study type (in vitro / ex vivo / RCT / cohort…), **anatomical origin of the
  material** (which organ/segment the cells, tissue, and samples came from),
  model systems, and sample sizes.
- `## Uwagi / ograniczenia` (optional but recommended) — honest caveats:
  study-type limits, **position in the evidence hierarchy** (mechanistic
  in vitro/ex vivo < cohort < RCT < meta-analysis), scope (which disease it
  actually concerns vs. the user's), conflicts of interest, and links to
  related notes with relative Markdown paths.

## Formatting rules (from project CLAUDE.md)

- Standard Markdown links `[text](relative/path.md)` with **relative** paths —
  notes must work in VSCode and Neovim, not only Obsidian.
- **No** Obsidian wikilinks `[[name]]`.
- Relative links from a note deep under `sources/papers/<cat>/<sub>/` back to
  the vault root need the right number of `../` (e.g. four levels up from
  `sources/papers/med/microbiota/` to reach `~/notes/Zdrowko/`).

## Notes

- This skill only **reads** the PDF and **writes** the summary note; it does not
  move or rename the PDF. To file a new download into the library first, use
  **library-paper-save**.
- CLAUDE.md also mentions a `./Badania` directory for summaries; this skill
  targets `sources/papers/` (mirroring the library). If the user wants it under
  `Badania/` instead, follow that naming convention there.
