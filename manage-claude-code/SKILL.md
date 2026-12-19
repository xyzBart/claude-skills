---
name: manage-claude-code
description: Gather and manage the user's custom Claude Code configuration (hooks, settings, scripts) in ~/.claude, and quickly add new customizations. Use when asked to view, change, or create Claude Code config such as TTS/read-aloud hooks, permission hooks, attribution, or other settings.json tweaks on this machine.
version: 1.0.0
allowed-tools: Bash, Read, Edit, Write, Glob, Grep
---

# manage-claude-code

Central place for the custom Claude Code setup on this machine. Config lives in
`~/.claude/settings.json` (and `settings.local.json`); helper scripts in `~/.claude/scripts/`.
For settings.json schema and the hook-construction/verification workflow, the `update-config`
skill is the authoritative reference — use it when editing hooks or permissions.

## Current customizations

### TTS — read responses aloud (Piper)

Spoken output via Piper → `aplay`. Voices installed in `~/.local/share/piper/`:
`en_US-lessac-medium` (English) and `pl_PL-gosia-medium` (Polish). Behaviors, all in
`~/.claude/settings.json`:

- **Persistent read-aloud + language** — say `tts on` (English) or `tts pl` (Polish) in a
  prompt to speak every response from then on; `tts off` to stop. The flag file
  `/tmp/claude_tts_always` holds the **chosen model name** (presence = on, contents = voice);
  the `Stop` hook reads it. Lives in `/tmp` (survives sessions, cleared on reboot) — not
  made reboot-persistent on purpose.
- **One-shot** — include `notify me` in a prompt to speak just that one response. Flag:
  `/tmp/claude_notify_once` (read once, then deleted). Defaults to English.
- **Permission dialogs** — `PermissionRequest` hook runs `~/.claude/scripts/permission_tts.py`,
  speaking when a confirmation dialog appears. Log: `/tmp/claude_perm_tts.log`.

Also: `Stop` strips markdown (`*`, backticks, `#`, bullets, link URLs) before synthesis so
Piper doesn't voice markup; `UserPromptSubmit` flushes in-flight audio so a new prompt stops
the previous reply (uses `[p]iper`-style bracket patterns to avoid pkill self-match).

Phrase matching is plain case-insensitive substring. Full hook JSON, Piper prerequisites,
and reboot-proofing notes:
→ `~/notes/IT/AI/Anthropic/ClaudeCode.md` (vault: IT → xyzBart/obsi-it)

**In progress / paused:** streaming TTS (read aloud *while* the reply prints, via the
`MessageDisplay` hook). Blocked on Piper's per-chunk cold-start; viable path is a
warm-Piper daemon + thin hook shim. Full findings & to-do → [tts-streaming-todo.md](tts-streaming-todo.md).

## Adding new customizations

1. Read the relevant file in `~/.claude/` first; merge, never replace arrays.
2. For hooks/permissions, follow the `update-config` skill (verify with pipe-tests + `jq -e`).
3. Document anything non-obvious in `~/notes/IT/AI/Anthropic/ClaudeCode.md` and mirror a short entry here.
