---
name: library-paper-save
description: File a downloaded scientific paper PDF into the personal paper library, renamed to the standard pattern and with corrected PDF metadata. Use when asked to save/file/sort a paper (artykuł/publikację) into the library, "add this paper to my library", or after downloading a paper that should be archived.
version: 1.2.0
allowed-tools: Bash, Read, AskUserQuestion, WebFetch, WebSearch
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

## Acquiring the PDF (when only a URL/DOI is given)

If the user gives a link/DOI rather than an already-downloaded file, get the PDF
**via the browser (Claude in Chrome) — this is the preferred method**, because it
transparently passes CAPTCHAs / Cloudflare bot checks that block `curl`/`wget` and
even in-page `fetch` (publisher sites like `gut.bmj.com`, and `pmc.ncbi.nlm.nih.gov`
serve the PDF only to a real top-level navigation).

Prereq (one-time, already done on this machine): Brave →
`brave://settings/downloads` → **"Ask where to save each file before downloading"
= OFF**, so downloads auto-save to `~/Downloads` with no dialog.

1. **Resolve an open-access PDF URL** from the DOI/landing URL. Prefer an OA copy:
   - `https://api.unpaywall.org/v2/<DOI>?email=bpfm1cloud1@fastmail.com` (read
     `oa_locations[].url_for_pdf`), and/or Europe PMC
     (`https://www.ebi.ac.uk/europepmc/webservices/rest/search?query=DOI:<DOI>&resultType=core&format=json`
     → `PMC<id>` → PMC PDF `https://pmc.ncbi.nlm.nih.gov/articles/PMC<id>/pdf/`).
   - Non-Cloudflare OA hosts (arXiv, institutional repos like DiVA) may download
     fine with plain `curl` — fine to try, but the browser path always works.
2. **Load the tools** (if deferred): one ToolSearch call for
   `mcp__claude-in-chrome__tabs_context_mcp,navigate,computer,javascript_tool`.
   `tabs_context_mcp(createIfEmpty:true)` to get a tab id.
3. **Navigate** the tab to the PDF URL (a real top-level nav clears the challenge),
   then `screenshot` to confirm the actual paper loaded (not a captcha page).
4. **Capture bytes + trigger an auto-save download** with `javascript_tool`
   (do NOT return the base64 to the model — the tool blocks base64 output, and it
   is unnecessary):
   ```js
   const r = await fetch(location.href, {credentials:'include'});
   const buf = new Uint8Array(await r.arrayBuffer());        // real PDF now (nav cleared CF)
   const blob = new Blob([buf], {type:'application/pdf'});
   const a = document.createElement('a');
   a.href = URL.createObjectURL(blob); a.download = 'paper.pdf';
   document.body.appendChild(a); a.click();
   ({bytes: buf.length, head: String.fromCharCode(...buf.slice(0,5))});  // expect %PDF-
   ```
   The file lands in `~/Downloads` with no dialog. Then proceed to the workflow
   below with `$SRC` = that file. (Delete the Downloads copy after filing.)

## Workflow

1. **Locate the source PDF.** Default to the most recent PDF in `~/Downloads`
   unless the user gives a path. Confirm it is a real PDF: `file "$SRC"` must say
   `PDF document` (not HTML/XML — that means a failed/blocked download; use the
   browser acquisition method above).

2. **Identify the paper.** Read its metadata and, if needed, the first page to get:
   - full **title**
   - **authors** (full list, in order, with correct diacritics)
   - **year** and **publication date** (issue date; note online-first date if different)
   - **DOI** — always record one (see below); it is a required metadata field
   ```bash
   pdfinfo "$SRC"
   pdftotext -f 1 -l 1 "$SRC" - | head -40
   ```
   If the embedded metadata is a typesetting artifact (e.g. `gutjnl195370 1331..1339`),
   get the real title/authors from the first page or a quick web lookup of the DOI.

   **Resolve + verify the DOI.** Grab it from the first page / embedded metadata if
   present, otherwise look it up by title. Then confirm it actually resolves before
   writing it — never embed a guessed DOI:
   - Crossref: `curl -s -A 'mailto:bpfm1cloud1@fastmail.com' https://api.crossref.org/works/<DOI>`
     (HTTP 200 = exists), or search by title with
     `.../works?query.bibliographic=<url-encoded title>&rows=3` and match title+year.
   - Publisher-ID DOIs are deterministic and reliable once the pattern is known:
     MDPI `10.3390/<journal><vol><issue><id>` (e.g. `nu11051004`), Hindawi
     `10.1155/<year>/<articleID>`, WJG/Baishideng `10.3748/wjg.v<vol>.i<issue>.<page>`
     and `10.4292/wjgpt.v<vol>.i<issue>.<page>`, ACG abstracts
     `10.14309/00000434-<YYYYMM0010NN>-00<abstract#>`.
   - If Crossref 404s (poorly-indexed journals, e.g. Histology & Histopathology
     `10.14670/HH-...`), verify via the `doi.org` redirect target instead:
     `curl -s -o /dev/null -w '%{redirect_url}' https://doi.org/<DOI>` should land on
     the correct article (e.g. the right start-page number).
   - Genuine edge case: some old conference abstracts truly have no DOI — only then
     skip the DOI field, and say so in the report.

   **No DOI (pre-DOI-era journal article)?** Look up a **PMID** instead before
   giving up on an identifier — common for journals/years that predate DOI
   assignment (e.g. *Alternative Therapies in Health and Medicine*, mid-1990s):
   `curl -s "https://www.ebi.ac.uk/europepmc/webservices/rest/search?query=<author>%20<key title words>&format=json"`
   and match on title+journal+year in the results (`pmid`, `doi`, `title`,
   `journalTitle`, `pubYear`). If Europe PMC's own `doi` field is empty but a
   `pmid` is found, use the PMID as the identifier in step 6. Only skip both
   fields (DOI and PMID) when neither resolves.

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
   author list (keep diacritics here, UTF-8), the publication date, the DOI (or
   PMID fallback), and keywords. Leave `PDF:Creator`/`PDF:Producer` (the
   authoring application) and the internal `CreationDate`/`ModDate` alone — those
   record how the file was produced, not the article's publication.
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
     -XMP-prism:DOI="<DOI>" \
     -Keywords="<comma-separated topic keywords + journal citation>" \
     "$F"
   ```
   - `-XMP-dc:Date` is the publication date (use issue month, `YYYY-MM`).
   - `-XMP-prism:DOI` is the verified DOI from step 2 (bare, no `doi:`/`https://`
     prefix). This is the canonical DOI field for scholarly PDFs; set it on every
     file that has one.
   - **No DOI (pre-DOI-era paper) but a PMID was found:** omit `-XMP-prism:DOI`
     and instead set `-XMP-dc:Identifier="PMID:<pmid>"` (e.g. `PMID:9359807`) —
     this is the library's convention for the identifier slot when DOI isn't
     available. Only omit both fields entirely if neither DOI nor PMID resolved.
   - Repeat `-XMP-dc:Creator+=` once per author, in order; the first uses `=`,
     the rest use `+=`, so the list has no empty leading entry.
   - Verify: `exiftool -Title -Author -XMP-dc:Creator -XMP-dc:Date -XMP-prism:DOI -XMP-dc:Identifier -Keywords "$F"`.

7. **Report** the final path, filename, chosen category, and the corrected
   title/authors/date.

## Notes

- Only the PDF Info `Keywords`/XMP fields are "tags"; this library does not use
  filesystem/desktop xattr tags.
- If a download produced HTML instead of a PDF (publisher Cloudflare wall),
  re-acquire it with the browser method in **Acquiring the PDF** above — the
  preferred path that bypasses CAPTCHAs / Cloudflare checks.
