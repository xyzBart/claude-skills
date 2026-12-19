# TTS streaming — findings & to-do

Status: **paused, to continue later.** Current deployed TTS is the reliable
full-message `Stop`-hook read (no streaming). This file records why streaming
was attempted, what we learned, and the one viable path forward.

## Goal

Read Claude Code responses aloud with minimal lag. Ideal: audio starts *while*
the reply is still printing, instead of only after the full message is on screen.

## Current deployed setup (reliable baseline)

Hooks in `~/.claude/settings.json`:

- **PermissionRequest** → `~/.claude/scripts/permission_tts.py` — speaks on confirmation dialogs (original, untouched).
- **UserPromptSubmit** → sets flags from phrases (`notify me` = one-shot, `tts on` / `tts off` = persistent) **+ flush** (kills any `piper --output-raw` / `aplay -q -r 22050` and clears `/tmp/claude_tts_queue/*`), so a new prompt stops lingering audio.
- **Stop** → if a flag is set, reads the whole reply: `jq -r '.last_assistant_message' | piper … --output-raw | aplay -q -r 22050 -f S16_LE -c 1 -t raw -`.

Flags: `/tmp/claude_tts_always` (persistent), `/tmp/claude_notify_once` (one-shot).
Piper model `en_US-lessac-medium` (22050 Hz, S16_LE mono), data dir `~/.local/share/piper`.

Limitation accepted: audio begins only after the text finishes printing (the
`Stop` hook fires at turn end). Fine in practice — a single whole-message synth
is continuous and Piper is quick once loaded.

## Why true streaming is hard — findings

### MessageDisplay hook: many calls, not one stream
Probed empirically (temporary logging hook dumping stdin). `MessageDisplay`
fires **once per chunk** (9 firings for one message), each a **separate,
short-lived process**. Per-firing stdin JSON fields:

| field | meaning |
|---|---|
| `delta` | the text chunk — **delta, not cumulative**; ~one markdown block, usually ends in `\n` |
| `index` | chunk number 0,1,2,… |
| `final` | `false` except `true` on the last chunk (end-of-message signal) |
| `message_id` | constant across one message's chunks; distinguishes messages |
| `turn_id`, `prompt_id`, `session_id`, `transcript_path`, `cwd`, `hook_event_name` | context |

No `last_assistant_message` here (that's only on `Stop` / `SubagentStop`).

### Root problem: per-chunk Piper cold-start
Each `MessageDisplay` firing is independent, so each must launch Piper, which
**cold-loads the model ~1.25 s every time**. Measured demo (4 sentences):

- chunked (one Piper launch per sentence): **~12.0 s total**, audible gap before each sentence
- single launch (all at once): **~7.7 s total**, continuous

So per-chunk streaming adds ~1.1 s dead air per extra chunk. On a long reply the
backlog grows faster than it drains (measured: queue stuck ~11, barely falling),
and the next-prompt flush then wipes the unplayed tail → you never hear the end.

### Secondary: overlap / plumbing races
The attempt used a `flock` lock + single detached drainer in
`~/.claude/scripts/tts_stream.sh` (queue dir `/tmp/claude_tts_queue/`, chunks as
nanosecond-named files). Observed `piper_running=2` at one point → serialization
occasionally broke (second drainer starting before the first released the lock;
worsened by flush-kill mid-play, detached subshell, and `piper`/`aplay` children
inheriting the lock fd). Overlap is a plumbing bug, not inherent to cold-start —
but it's fragility that only exists because we juggle many stateless calls.

### No hook gives a single streamed call
Re-checked docs + ecosystem. Every hook is request/response per firing; none
keeps a long-lived process reading the response incrementally. `async` /
`asyncRewake` only mean "run in background," not streaming. True single-process
streaming exists only via `--input-format stream-json` / `--output-format
stream-json`, which is how you *run* Claude Code as a worker — not available to
hooks in an interactive session.

## The only viable streaming path: warm-Piper + shim

"Hook shim pattern" = keep the many `MessageDisplay` calls thin (a **shim** that
just forwards its `delta` over a socket/HTTP and exits) and put the state in one
**persistent daemon** that holds a **warm Piper model** and owns a single
sequential `aplay`. Fixes everything: model loads once (no cold-start backlog),
one owner of playback (no lock races), shim returns instantly (no 10 s timeout).

Two build options:
1. **Warm Piper HTTP server** — `pipx install piper-tts` ships `python -m
   piper.http_server`; run as a systemd *user* service; shim = `curl
   --data-binary @- http://localhost:PORT | aplay …`. Least custom code.
2. **Custom Unix-socket daemon** — small script owning warm Piper + one
   sequential player. More control over ordering/interrupt, more code.

## TO-DO (next session)

- [ ] Decide: build warm-Piper streaming (option 1) vs keep current `Stop` read.
- [ ] If building: `pipx install piper-tts`, verify `python -m piper.http_server` loads `en_US-lessac-medium`, benchmark per-chunk latency (expect ≪1.25 s).
- [ ] Create a user systemd service for the server; confirm it survives across sessions.
- [ ] Rewrite `MessageDisplay` hook as a thin shim (curl delta → server → single `aplay`), with in-order playback and `final`/flush handling.
- [ ] Keep `Stop` read as fallback; ensure the two don't double-speak.
- [ ] Decide fate of unused `~/.claude/scripts/tts_stream.sh` (flock queue) — delete or repurpose.
- [ ] Remove the now-stale `pkill -f tts_stream.sh` from the UserPromptSubmit flush once streaming is finalized.
- [ ] Update main note `~/notes/IT/AI/Anthropic/ClaudeCode.md` + `SKILL.md` with the final design.

## Artifacts
- Cold-start demo: `~/.claude/scripts/tts_coldstart_demo.sh` *(if moved from scratchpad; else regenerate — plays 4 sentences chunked vs single-launch with timings)*.
- Unused queue impl: `~/.claude/scripts/tts_stream.sh`.
