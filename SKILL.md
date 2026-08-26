---
name: genimage
description: "Generate or edit images from a text prompt using OpenAI's gpt-image-2 through the Codex CLI, billed to the user's own ChatGPT subscription — no API key and no per-image charge. Handles the awkward parts: finds a codex that a Node version switch has hidden from PATH, gates on login before spending a turn, and translates an expired OAuth token, a hit usage cap, or a too-low plan into one named error with a fix instead of raw transport noise. Use whenever someone asks to generate, create, make, draw, render, or edit an image, picture, logo, icon, or illustration from the terminal. Commands: /genimage:setup, /genimage:doctor, /genimage:generate, /genimage:edit."
license: MIT
allowed-tools:
  - Bash(*)
  - Read(*)
metadata:
  version: "0.1.0"
  repository: https://github.com/ZorCorp/genimage
---

# genimage

Claude cannot generate images itself. This skill delegates to the **Codex CLI**, which
carries a built-in `gpt-image-2` tool that runs against the user's **ChatGPT subscription**
(Plus or higher) — no API key, no separate billing.

```
prompt  →  codex exec (gpt-image-2)  →  <name>.png on disk  →  shown inline
```

**Scope:** this skill generates and edits raster images. It does not write code, design
multi-page documents, or manage an image library. Codex runs with `-s workspace-write`, so
every prompt explicitly forbids it from writing anything but the PNG.

## Prerequisites

- **Codex CLI** — `npm i -g @openai/codex` (needs Node 18+). `scripts/ensure_codex.sh`
  locates it, including copies hidden by a Node version switch.
- **A ChatGPT Plus (or higher) subscription**, logged in via `codex login`. Browser OAuth —
  the user must complete it themselves.
- Nothing else. No API key, no config file, no MCP server.

## Commands

| Command | Does |
|---|---|
| `/genimage:setup` | One-time: verify codex is installed, then walk the user through `codex login`. Idempotent. |
| `/genimage:doctor` | Report every gate without changing anything. Start here when something breaks. |
| `/genimage:generate` | Prompt → PNG at a path you choose. |
| `/genimage:edit` | Existing image + instruction → new PNG. |

All four are thin wrappers over `scripts/genimage.sh`, which is also usable directly:

```bash
sh "${CLAUDE_PLUGIN_ROOT}/scripts/genimage.sh" doctor
sh "${CLAUDE_PLUGIN_ROOT}/scripts/genimage.sh" generate --out ~/Desktop/logo.png --prompt "..."
```

On success the **last stdout line is the absolute path** of the PNG. Read that file so it
renders inline for the user, then report where it went.

## The three gates

Checking "is codex installed" is not enough. There are three independent ways this fails,
and only the first two can be checked in advance.

| # | Gate | How | On failure |
|---|---|---|---|
| 1 | Binary present | `ensure_codex.sh` | `CODEX_NOT_INSTALLED` / `CODEX_ON_OTHER_NODE` |
| 2 | Authenticated | `codex login status` | `CODEX_NOT_LOGGED_IN` |
| 3 | Token actually valid | **only a real run proves it** | `CODEX_TOKEN_STALE` |

Gate 3 is the subtle one. `codex login status` prints `Logged in using ChatGPT` even when
the OAuth refresh token is dead; the truth only appears mid-run as `HTTP 401
unauthorized_unknown`. **Never treat a clean `login status` as proof.** The engine catches
the 401 and names it.

## Prompting notes

Append these to the description and they are honoured:

- Size — `1024x1024`, landscape `1536x1024`, portrait `1024x1536`
- `transparent background`, `high quality`
- Style — `flat vector illustration`, `photorealistic`, `line art`

Keep the instruction to Codex tightly scoped. `-s workspace-write` lets it write files, so
the wrapper always says *"Do not write any code, scripts, or other files"* — without that it
will sometimes decide to build a script that generates the image instead of just generating it.

## Errors

| Code | Meaning | Fix |
|---|---|---|
| `CODEX_NOT_INSTALLED` | No codex anywhere on the machine | `npm i -g @openai/codex` (Node 18+) |
| `CODEX_ON_OTHER_NODE` | Installed, but under an inactive Node version | `nvm use <ver>`, or reinstall on the active toolchain |
| `CODEX_NOT_LOGGED_IN` | Cleanly logged out | `codex login` — browser OAuth, user only |
| `CODEX_TOKEN_STALE` | 401 mid-run despite `login status` saying otherwise | `codex logout && codex login` |
| `CODEX_RATE_LIMITED` | Usage cap hit | Wait for the window. No API-key fallback exists on subscription auth |
| `CODEX_PLAN_TOO_LOW` | Free tier — images need Plus+ | Upgrade, or use a different account |
| `NO_IMAGE_PRODUCED` | Codex exited 0 but wrote no PNG | Re-run; if it persists the prompt probably read as a coding task |
| `CODEX_FAILED` | Anything else | Last 20 lines of codex output are printed verbatim |

### Why `CODEX_ON_OTHER_NODE` is its own code

`npm i -g` under nvm, volta, asdf, or fnm installs into the **active Node version's** bin
directory. Switch Node and codex vanishes from PATH while remaining perfectly installed.
Reported as "not installed", the user reinstalls and lands in the same trap on the next
switch. The gate searches those roots and tests for *presence*, not runnability — codex is a
`#!/usr/bin/env node` script, so a copy under an inactive version genuinely cannot execute,
and demanding that it run would misreport it as missing.

## Hard don'ts

- **Never print the contents of `~/.codex/auth.json`.** It holds a live OAuth refresh token.
  Reporting `auth_mode` is fine; token values are not. `doctor` follows this rule.
- **Never ask the user to paste an API key or token into chat.**
- **Don't switch this to the OpenAI API** because a run failed. Subscription billing is the
  whole point; an API key is a different cost model and needs the user's explicit say-so.
  (If `OPENAI_API_KEY` is already exported, Codex may use it — `doctor` reports `auth_mode`
  so you can tell which is in play.)
- **Don't retry a `CODEX_TOKEN_STALE` failure.** It cannot succeed until the user re-auths.
- **Don't run `codex login` and claim it is done.** The skill can start the flow and hand
  over the URL, but a human must finish it in the browser.

## Cost

Image turns burn Codex usage faster than text, but less dramatically than the folklore
suggests: measured on a Plus account, 47 images across two days consumed **18% of the weekly
allowance**. Check any time with `/genimage:doctor`; Codex reports its own remaining
percentage in the `rate_limits` block of any run.
