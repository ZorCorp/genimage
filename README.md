# genimage

Generate and edit images from the terminal with OpenAI's **gpt-image-2**, billed to your own
**ChatGPT subscription** through the Codex CLI. No API key, no per-image charge.

```
/genimage:generate a red panda coding at a laptop, flat vector, 1024x1024
```

## Install

```
/plugin marketplace add ZorCorp/zorskill
/plugin install genimage
/genimage:setup
```

## Requirements

- **Codex CLI** — `npm i -g @openai/codex` (Node 18+)
- **ChatGPT Plus or higher**, authenticated with `codex login`

`/genimage:setup` checks both and tells you exactly what is missing. `/genimage:doctor`
re-checks any time without changing anything.

## Commands

| Command | Does |
|---|---|
| `/genimage:setup` | Verify codex, then walk through ChatGPT login. Idempotent. |
| `/genimage:doctor` | Report every gate, change nothing. |
| `/genimage:generate` | Prompt → PNG. |
| `/genimage:edit` | Existing image + instruction → new PNG. |

Size and style go in the prompt: `1024x1024`, `landscape 1536x1024`,
`transparent background`, `flat vector illustration`.

## Why the failure handling is the interesting part

Three things go wrong with this setup, and only two can be checked in advance:

1. **codex isn't installed** — easy.
2. **codex is installed but invisible.** `npm i -g` under nvm/volta/asdf/fnm installs into the
   *active Node version's* bin directory. Switch Node and `which codex` finds nothing while
   codex sits there, perfectly installed. This gets its own error (`CODEX_ON_OTHER_NODE`)
   naming the exact `nvm use` that fixes it, because the obvious remedy — reinstall — just
   recreates the trap on the next switch.
3. **The token is stale.** `codex login status` prints `Logged in using ChatGPT` even when the
   OAuth refresh token is dead. The truth only surfaces *mid-run* as `HTTP 401
   unauthorized_unknown`. Nothing can pre-flight it, so every run is funnelled through one
   wrapper that catches the 401 and reports `CODEX_TOKEN_STALE` with the two-command fix.

Every failure is a named code with a remedy — see the table in [SKILL.md](SKILL.md).

## Cost

Measured on a Plus account: **47 images over two days used 18% of the weekly allowance.**
Image turns cost more than text turns, but far less than the "3–5× faster" folklore implies,
largely because prompt caching absorbs most of the input. There is no API-key fallback when
the cap is hit — that is the trade for not paying per image.

## Tests

```bash
sh tests/run.sh
```

14 assertions, no network and no Codex usage — a stub `codex` on `PATH` stands in, which is
how the 401, quota, and plan paths get tested without an actually-broken account.

## License

MIT
