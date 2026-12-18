---
name: library-paper-save
description: File a downloaded scientific paper PDF into the personal paper library, renamed to the standard pattern and with corrected PDF metadata. Use when asked to save/file/sort a paper (artykuł/publikację) into the library, "add this paper to my library", or after downloading a paper that should be archived.
version: 1.0.0
allowed-tools: Bash, Read, AskUserQuestion
---

# Save a paper to the library

Takes a paper PDF (usually just downloaded, in `~/Downloads`, or a path the user
gives), files it into the personal paper library under the right category,
renames it to the standard pattern, and fixes its PDF metadata.

## Library layout

- Library root: `~/library`
- Papers root: `~/library/papers`  ← all papers live here
- The directories directly under `papers/` are **categories**, e.g.:
  - `med` = medicine
  - `IT` = IT / software
  - `AI`, `Mikrobiota`, `Niedobory` (nutrient deficiencies), `Psycho`, etc.
- Categories may have **sub-categories** (e.g. `med/microbiota`). Place the paper
  in the most specific existing directory that fits.

Run `ls -1 ~/library/papers/` (and one level deeper for a chosen category) to see
the current categories before deciding.

## Workflow

1. **Locate the source PDF.** Default to the most recent PDF in `~/Downloads`
   unless the user gives a path. Confirm it is a real PDF: `file "$SRC"` must say
   `PDF document` (not HTML/XML — that means a failed/blocked download).

2. **Identify the paper.** Read its metadata and, if needed, the first page to get:
   - full **title**
   - **authors** (full list, in order, with correct diacritics)
   - **year** and **publication date** (issue date; note online-first date if different)
   - DOI if available
   ```bash
   pdfinfo "$SRC"
   pdftotext -f 1 -l 1 "$SRC" - | head -40
   ```
   If the embedded metadata is a typesetting artifact (e.g. `gutjnl195370 1331..1339`),
   get the real title/authors from the first page or a quick web lookup of the DOI.

3. **Pick the category.**
   - Choose the best-fitting existing directory under `~/library/papers/`.
   - **If unsure, ask the user** (AskUserQuestion) which category — and whether a
     **new category directory** should be created. Don't guess silently.
   - Create the directory with `mkdir -p` once the category is settled.

4. **Build the filename** — pattern (same as existing files):
   `<year><FirstAuthorLastName><TitleInPascalCase>.pdf`, the whole thing camelCase,
   **first author's last name only**, every word of the title capitalised and
   concatenated with no spaces. Strip punctuation and apostrophes, treat hyphens as
   word boundaries, transliterate diacritics in the *filename only* (ASCII).
   - **Remove characters that conflict with Unix shell commands** so the name is a
     bare word of letters and digits only — drop (don't replace with `_`):
     apostrophes `'`, `;` `:` `,`, `()[]{}`, `&`, `?`, `*`, quotes, slashes, and
     whitespace. E.g. `Crohn's` → `Crohns`, `M-cells:` → `MCells` (done for the
     Roberts 2010 example). This keeps the file safe to pass around unquoted.
   - Example: year `2010`, first author `Carol L Roberts`, title
     *"Translocation of Crohn's disease Escherichia coli across M-cells: contrasting
     effects of soluble plant fibres and emulsifiers"* →
     `2010RobertsTranslocationOfCrohnsDiseaseEscherichiaColiAcrossMCellsContrastingEffectsOfSolublePlantFibresAndEmulsifiers.pdf`
   - Keep the full title; long filenames are fine.

5. **Move** the file:
   ```bash
   mv -i "$SRC" ~/library/papers/<category>/<newname>.pdf
   ```
   Use `-i` (never clobber an existing file silently); if it exists, tell the user.

6. **Always fix the PDF metadata** with exiftool — set the human title, the full
   author list (keep diacritics here, UTF-8), the publication date, and keywords.
   Leave `PDF:Creator`/`PDF:Producer` (the authoring application) and the internal
   `CreationDate`/`ModDate` alone — those record how the file was produced, not the
   article's publication.
   ```bash
   F=~/library/papers/<category>/<newname>.pdf
   TITLE="<full human title>"
   # clear any stray list first, then set cleanly
   exiftool -overwrite_original -charset UTF8 -XMP-dc:Creator= "$F" >/dev/null
   exiftool -overwrite_original -charset UTF8 \
     -Title="$TITLE" \
     -XMP-dc:Title="$TITLE" \
     -Author="<Author1, Author2, ...>" \
     -XMP-dc:Creator="<Author1>" \
     -XMP-dc:Creator+="<Author2>" \
     -XMP-dc:Creator+="<...>" \
     -XMP-dc:Date="<YYYY-MM>" \
     -Keywords="<comma-separated topic keywords + journal citation>" \
     "$F"
   ```
   - `-XMP-dc:Date` is the publication date (use issue month, `YYYY-MM`).
   - Repeat `-XMP-dc:Creator+=` once per author, in order; the first uses `=`,
     the rest use `+=`, so the list has no empty leading entry.
   - Verify: `exiftool -Title -Author -XMP-dc:Creator -XMP-dc:Date -Keywords "$F"`.

7. **Report** the final path, filename, chosen category, and the corrected
   title/authors/date.

## Notes

- Only the PDF Info `Keywords`/XMP fields are "tags"; this library does not use
  filesystem/desktop xattr tags.
- If the download produced HTML instead of a PDF (publisher Cloudflare wall), it
  needs re-downloading via the browser first — that is out of scope for this skill.
