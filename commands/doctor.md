---
description: Report every prerequisite — codex binary, auth mode, login status — without changing anything. Start here when generation fails.
---

Usage: `/genimage:doctor`

Read-only. Reports which gate is failing and nothing else.

! sh "${CLAUDE_PLUGIN_ROOT}/scripts/genimage.sh" doctor

Interpreting the output:

- **`codex binary: MISSING or shadowed`** → gate 1. Run `/genimage:setup`.
- **`auth mode: chatgpt`** → billing goes to the ChatGPT subscription, as intended.
  `apikey` means an `OPENAI_API_KEY` is in play and the user is paying per image — worth
  flagging to them, since this plugin is built around subscription billing.
- **`login status`** anything but `Logged in using ChatGPT` → gate 2, run `/genimage:setup`.
- **`token validity`** is deliberately not checked. It cannot be. A clean `login status`
  alongside a failing generation means `CODEX_TOKEN_STALE` — the fix is
  `codex logout && codex login`.

Report what it printed. Do not paste the contents of any file under `~/.codex/`.
