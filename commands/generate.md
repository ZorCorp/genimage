---
description: Generate an image from a text prompt and save it as a PNG.
argument-hint: "<prompt> [--out <path.png>]"
---

Usage: `/genimage:generate <prompt> [--out <path.png>]`

1. **Pick the output path.** If `--out` is absent, use the current working directory with a
   descriptive kebab-case name (`red-panda-coding.png`). Ask only when the destination is
   genuinely ambiguous — otherwise choose, generate, and say where it went.
2. **Run it.** Size and style go in the prompt text, not as flags — append `1024x1024`,
   `landscape 1536x1024`, `transparent background`, `flat vector illustration` as needed.

   ```bash
   sh "${CLAUDE_PLUGIN_ROOT}/scripts/genimage.sh" generate \
       --out "<ABSOLUTE_PATH>.png" --prompt "<PROMPT>"
   ```

3. **Show it.** On success the last stdout line is the absolute path. `Read` that file so it
   renders inline, then report the path.

On a named error (`CODEX_TOKEN_STALE`, `CODEX_RATE_LIMITED`, …) relay the message and its
fix. **Do not retry** — every one of these needs a human action first, and a retry just
spends another turn against the usage cap.
