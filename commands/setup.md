---
description: One-time setup — verify the Codex CLI is installed and reachable, then walk the user through ChatGPT login. Idempotent and safe to re-run.
argument-hint: "[--install]"
---

Usage: `/genimage:setup [--install]`

Runs the first-run sequence: locate a usable `codex`, then confirm ChatGPT OAuth.

! sh "${CLAUDE_PLUGIN_ROOT}/scripts/ensure_codex.sh" $ARGUMENTS

**If that failed:**

- `CODEX_NOT_INSTALLED` — installing is invasive (a global npm package), so **ask before
  running it**. With the user's go-ahead: `/genimage:setup --install`, or
  `npm i -g @openai/codex` directly. If npm itself is missing, they need Node 18+ first —
  do not try to install Node for them.
- `CODEX_ON_OTHER_NODE` — do **not** reinstall reflexively. The message names the exact
  `nvm use <ver>` that fixes it; reinstalling only works until the next version switch.

**If it printed a path**, check authentication:

! sh "${CLAUDE_PLUGIN_ROOT}/scripts/genimage.sh" doctor

If `login status` is not `Logged in using ChatGPT`, the user must authenticate themselves —
browser OAuth cannot be automated. You *may* start the flow for them and hand over the URL:

```bash
codex login          # prints a localhost URL; the user finishes in the browser
```

Run it in the background, relay the `https://auth.openai.com/...` URL, and wait for
`Successfully logged in`. Never claim login succeeded without seeing that line.

Image generation requires **ChatGPT Plus or higher**. A free account authenticates fine and
then fails at generation time with `CODEX_PLAN_TOO_LOW`.

Never echo `~/.codex/auth.json`, and never ask for a token or API key in chat.
