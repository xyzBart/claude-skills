---
name: manage-nvim
description: Use when inspecting, changing, or documenting the Neovim setup on uzer-Latitude-5420 — a near-stock LazyVim config used mainly for markdown note-taking. Covers how nvim is installed (AppImage), the config repo layout, what deviates from the stock LazyVim starter, and a running log of config changes. Check here before re-deriving the install source, config structure, or markdown/linting tweaks from scratch.
version: 1.0.0
allowed-tools: Bash, Read, Edit, Write, Glob, Grep
---

# Manage Neovim (LazyVim) on uzer-Latitude-5420

Near-stock **LazyVim**, customized into a **markdown note-taking** setup.

## Install

- Binary: `/home/uzer/.local/bin/nvim` — a single ~11 MB file, **not** apt/snap,
  **not** a symlink. It is the official Neovim **AppImage** (ELF with `AI\x02`
  magic at offset 8; at runtime `$VIMRUNTIME` resolves under `/tmp/.mount_nvim*`).
- Current version: **NVIM v0.12.2** (as of this writing).
- **To update**: download the newer `nvim-linux-x86_64.appimage` from the Neovim
  GitHub releases and overwrite that one file (`chmod +x` it).
- Plugin/runtime state: `~/.local/share/nvim/` (`lazy`, `mason`, `site`).

## Config repo

- Path: `~/.config/nvim/` — **its own git repo**, remote
  `github.com/xyzBart/nvim-config.git`, branch `master`.
- Not auto-committed. Commit/push explicitly after changes.
- It's the LazyVim starter: `init.lua` → `require("config.lazy")`, plus
  `lua/config/{lazy,options,keymaps,autocmds}.lua` and `lua/plugins/*.lua`.

### What's stock (left untouched — don't bother diffing these)

`init.lua`, `lua/config/options.lua`, `lua/config/keymaps.lua`,
`lua/config/lazy.lua`, `lua/plugins/example.lua` (the disabled
`if true then return {} end` example), `.neoconf.json`.

### What's customized (deviations from the stock starter)

1. **Extras enabled** (`lazyvim.json`, default starter enables none):
   - `lazyvim.plugins.extras.lang.markdown` — markdown pack; pulls in
     markdownlint-cli2, marksman, render-markdown.nvim, markdown-toc, prettier.
   - `lazyvim.plugins.extras.editor.aerial` — code-outline sidebar.
2. **`lua/config/autocmds.lua`** — auto-opens the Aerial outline on markdown
   files (`AerialOpen!` on `FileType markdown`).
3. **`lua/plugins/render-markdown.lua`** — overrides render-markdown.nvim heading
   icons (custom nerd-font glyphs).
4. **`lua/plugins/markdownlint.lua` + `markdownlint.yaml`** — disables the
   markdownlint MD013 line-length rule (see log below).
_(no-neck-pain markdown padding was tried and then removed — see log/gotcha.)_

## How the markdown linting works (important gotcha)

- Diagnostics like `error MD013/line-length Line length [Expected: 80; Actual: N]`
  come from **markdownlint-cli2**, run by **nvim-lint** (not the LSP), per the
  LazyVim markdown extra: `linters_by_ft = { markdown = { "markdownlint-cli2" } }`.
- nvim-lint runs it over **stdin** (`markdownlint-cli2 -`), so cli2 **cannot**
  discover any per-directory `.markdownlint.*` config — there is no file dir to
  search. Dropping a config in `~` or a project dir does **nothing** for nvim.
  (cli2 also only reads dir config from its CWD, never walking up to parents.)
- The working fix is to make nvim-lint pass `--config <path>` explicitly. We keep
  that config **inside the nvim repo** so the whole fix is self-contained and
  versioned.

Current `lua/plugins/markdownlint.lua`:

```lua
return {
  {
    "mfussenegger/nvim-lint",
    opts = function(_, opts)
      require("lint").linters["markdownlint-cli2"].args = {
        "--config",
        vim.fn.stdpath("config") .. "/markdownlint.yaml",
        "-",
      }
      return opts
    end,
  },
}
```

And `~/.config/nvim/markdownlint.yaml` holds `MD013: false`. To change the limit
instead of disabling, use `MD013: { line_length: 120 }`.

### Verify a linting change end-to-end

```bash
# how nvim-lint actually calls it (stdin). Expect 0 MD013 hits:
~/.local/share/nvim/mason/bin/markdownlint-cli2 \
  --config ~/.config/nvim/markdownlint.yaml - < some_file.md 2>&1 | grep -c MD013

# confirm nvim applies the args:
cd ~/some/dir && nvim --headless \
  -c 'lua vim.defer_fn(function() print(vim.inspect(require("lint").linters["markdownlint-cli2"].args)) vim.cmd("qa!") end, 500)' 2>&1 | tail
```

To see a change in an already-open buffer: `:w` or `:lua require("lint").try_lint()`.

## no-neck-pain ↔ explorer gotcha (REMOVED — kept as a warning)

**Status: removed on 2026-12-26.** no-neck-pain never coexisted cleanly with
this setup (snacks explorer + Aerial both open) and kept behaving strangely
even after the integration fix below. If markdown left/right padding is wanted
again, don't just re-add no-neck-pain — expect this fight. Consider instead a
simpler approach (e.g. manual-only toggle, or `zen-mode.nvim` for a focus view).
Details of why it was hard:


- LazyVim's default file explorer (`<leader>e`) is **snacks.nvim**, not neo-tree.
  Its left-docked split filetype is **`snacks_layout_box`** (the visible
  picker list/input are *floats* on top). no-neck-pain integration keys must
  match that exact filetype, so `snacks_layout_box = { position = "left" }`.
- snacks sets that filetype **asynchronously**, so no-neck-pain's native
  window-open rescan misses the integration → it double-pads and squishes the
  text to ~35 cols with a weird empty gap between explorer and text. The fix in
  `no-neck-pain.lua` forces a rescan (disable + re-enable once focus is back on
  markdown) so the integration applies and the text keeps its width.
- The snacks explorer is a **persistent sidebar** (toggle with `<leader>e`; it
  does NOT dismiss on `<Esc>`).

### Debugging layout with a sized pty (no GUI needed)

Headless nvim is stuck at 80 cols. To measure real multi-panel layouts, drive
nvim through a Python `pty.fork()` with `TIOCSWINSZ` set to e.g. 180x50, a
background thread **draining** the pty (else nvim blocks on a full buffer),
`TERM=xterm-256color`, then send keystrokes and have a `:luafile` helper dump
`nvim_win_get_config`/`_position`/`_width`/filetype per window to a file. The
working scripts for this live in the session scratchpad; recreate if needed.

## Commit/push

```bash
cd ~/.config/nvim
git add -A && git commit -m "<what changed>" && git push origin HEAD
```

## Change log

- **2026-12-26** — **Removed no-neck-pain** (deleted `no-neck-pain.lua`, Lazy
  clean). It kept behaving strangely with the snacks explorer + Aerial open even
  after the integration fix; user asked to turn it off. Markdown now has no
  left/right padding. Commit `77173b8`.
- **2026-12-26** — Fixed no-neck-pain squishing markdown text when the snacks
  explorer is open: registered `snacks_layout_box`/`aerial`/`neo-tree`
  integrations and a rescan-on-explorer-open workaround (async filetype). Width
  set to 80 (user tweak). Commit `6091a4d`. See the gotcha section above.
- **2026-12-25** — Added `no-neck-pain.nvim` (v3.0.8) for left/right markdown
  padding: `lua/plugins/no-neck-pain.lua`, auto-on for markdown (per-tab,
  `width = 100`), `<leader>np` toggle, Aerial integration. Committed `9ce9467`.
- **2026-12-25** — Disabled markdownlint `MD013` (line-length). Added
  `markdownlint.yaml` (`MD013: false`) and `lua/plugins/markdownlint.lua`
  (points nvim-lint's markdownlint-cli2 at that repo-local config via `--config`,
  since stdin-mode cli2 can't auto-discover config). Committed `afffa2b`, pushed
  to `xyzBart/nvim-config`. Pre-existing customizations before this (part of the
  "Initial config" commit): markdown + aerial extras, markdown→Aerial autocmd,
  render-markdown heading-icon override.
