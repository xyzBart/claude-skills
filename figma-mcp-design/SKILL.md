---
name: figma-mcp-design
description: Use when driving Figma from Claude Code to create or edit UI designs (screens, mockups, components) via the official Figma MCP server, and verifying the result. Covers the verified setup on this machine (Full seat on a free/Starter plan), free-tier limitations, the Brave extension for browser verification, the build-with-scripts workflow, and the node.screenshot() verify path that costs zero MCP read budget. Check this before re-deriving Figma MCP setup or re-hitting the same free-tier / fill / orphan-frame gotchas.
version: 1.0.0
allowed-tools: Bash, Read, Edit, Write
---

# Drive Figma from Claude Code (MCP + design)

Create and edit Figma UI designs programmatically from Claude Code via the
**official Figma MCP server**, verify them, and export assets. Personal use.
Longer narrative notes (Figma vs Penpot, workflow rationale) live in
`~/kasuj/figma.md`.

## Account & setup (verified 2026-11-25)

- MCP server added at **user scope**:
  ```
  claude mcp add --transport http figma https://mcp.figma.com/mcp --scope user
  ```
  Authenticate with `/mcp` → figma → Authenticate (OAuth in browser). Persists
  across sessions; shows `✔ Connected` once done.
- Account: handle **Bartek**, email `bartosz.pietrasiak@gmail.com`, plan
  **DreamTeam** (tier `starter` = free), **Full seat**.
- `whoami` confirms the account/seat/plan and is the debug tool for access or
  rate-limit issues.

## Free-tier (Starter) limitations — important

The free plan is restrictive. Confirmed by hitting the upsell walls:

- **1 folder only.** You **cannot create new folders or team projects** on free
  (the "+ Folder" / new-project buttons show "Upgrade to create more"). Existing
  team projects here: **Tutorials** (projectId `26421804`) and **Design system**.
- **3 files per folder**, **3 pages per Figma design file**.
- **Drafts are unlimited** but Drafts also offer **no "New folder"** option on free.
- **~20 read-tool calls per month** for `get_screenshot` / `get_design_context` /
  `get_metadata` etc. (the capped "read" budget). Write-to-canvas is separate.
- **Full seat** means writes can target **team files**, not just personal drafts.
- **Write-to-canvas tools are free during beta**, but Figma has said they will
  **become a usage-based paid feature** later. Treat as "free for now."

Practical consequence: put new work **inside an existing folder** (e.g. Tutorials,
`projectId 26421804`) rather than making a new one. Multiple screens live as
**frames inside one file** — a folder per app is not needed anyway.

## Verification — prefer node.screenshot() (zero read-cap cost)

Three ways to "see" the result; pick by who is driving:

1. **`node.screenshot()` inside `use_figma`** — BEST for work Claude is driving.
   It renders the node inline via the **write** tool, so it costs **zero** of the
   ~20/month MCP read budget, needs no browser, and works fully headless.
   ```js
   const node = await figma.getNodeByIdAsync('4:2');
   return await node.screenshot();
   ```
   This is cleaner than the browser-screenshot plan for agent-driven building.
2. **claude-in-chrome browser screenshot** — best when you need to capture what
   the *user* sees, or operate while they focus elsewhere. Captures the Figma tab
   even when **Brave is unfocused / minimized / on another workspace** (confirmed).
   Free, unlimited, also zero read-cap. See "Browser extension" below.
3. **`get_screenshot` MCP tool** — server-side render, fully background, but
   **counts against the ~20/month read cap**. Use sparingly, only when you need a
   precise node render outside a `use_figma` call.

## Browser extension (claude-in-chrome) — for option 2

- The extension did **NOT** connect on Chromium; **Brave** worked. (Google Chrome
  expected to work too.)
- The extension → Claude Code bridge is detected **only at the start of a new
  session**. Running `/chrome` repeatedly mid-session after a decline does nothing
  — **restart Claude Code** to pick it up.
- The extension itself requires a **Claude account** login to activate (separate
  from the Figma login that lets it see the tab).
- Before browser actions: `list_connected_browsers` → `select_browser <deviceId>`
  (deviceId changes per connection) → `tabs_context_mcp` → `navigate` → `computer`
  screenshots. Use `browser_batch` to chain clicks/navigate/screenshot in one call.

## Build workflow (the model)

Changes are made by **sending one JavaScript program per `use_figma` call** that
runs in Figma's plugin runtime — NOT one MCP call per element. One call builds a
whole screen; a tiny follow-up call fixes anything wrong.

1. **Create the file** (needs the `figma-create-new-file` skill resource first):
   ```
   create_new_file(fileName, planKey="team::953256562125537831",
                   editorType="design", projectId="26421804")  // Tutorials folder
   ```
   Returns `file_key` + URL.
2. **`create_session(fileKey, description)`** → reuse the returned `sessionId` on
   every subsequent file tool call.
3. **Load skill resources before writing** (via `ReadMcpResourceTool`, server
   `figma`): `skill://figma/figma-use/SKILL.md` and — for visible design —
   `skill://figma/figma-generate-design/SKILL.md`. Pass
   `skillNames="resource:figma-use,resource:figma-generate-design"` on each
   `use_figma` write.
4. **Build** screens as auto-layout frames with real text (editable). Build heavy
   screens in parallel (N `use_figma` calls in one message) with fixed x-positions.
5. **Verify** with `node.screenshot()` (option 1 above).
6. **Fix** with a small follow-up `use_figma` call, passing prior node IDs as
   **string literals** (no state persists across calls).

## Gotchas hit on this machine (don't re-learn)

- **`createAutoLayout()` / `createFrame()` default to a white fill.** Invisible on
  white screens, but shows as a **white block on colored backgrounds** (e.g. a
  progress card). Set `node.fills = []` on transparent-intended containers.
- **Unused `figma.createFrame()` leaves an orphan** empty 100×100 frame named
  "Frame" at (0,0). Don't create frames you don't append; clean up strays.
- **Colors are 0–1**, not 0–255. Paint `color` is `{r,g,b}` only; opacity at paint
  level (`{type:'SOLID',color,opacity}`).
- **Load fonts before creating/editing text** (`Inter` is preloaded; style is
  "Semi Bold" not "SemiBold").
- **Set `layoutSizingHorizontal/Vertical='FILL'/'HUG'` AFTER `appendChild`** —
  a node must be inside its auto-layout parent first.
- **Always `return` created/mutated node IDs** — `return` is the only output
  channel (`console.log` is invisible); you need the IDs for follow-up edits.
- **Icons**: use `figma.createNodeFromSvg(svgString)` (with explicit width/height +
  viewBox), never reconstruct from rotated primitives.

## Current project

File **ClaudeCode** (`fileKey 46Q3nFUGiENytCOCNpI8Ef`) in the **Tutorials** folder
— a Habit Tracker mockup with 3 Android screens (Login, Today, Add Habit),
360×800 dp, light theme, indigo `#4F46E5`, Inter.
