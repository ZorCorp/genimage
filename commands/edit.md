---
description: Edit an existing image with a text instruction, writing the result to a new PNG.
argument-hint: "<source-image> <instruction> [--out <path.png>]"
---

Usage: `/genimage:edit <source-image> <instruction> [--out <path.png>]`

```bash
sh "${CLAUDE_PLUGIN_ROOT}/scripts/genimage.sh" edit \
    --in "<SOURCE>" --out "<ABSOLUTE_PATH>.png" --prompt "<INSTRUCTION>"
```

- **Default to a new file**, e.g. `<source>-edited.png`. Overwrite the original only when
  the user explicitly asks — the source may be the only copy.
- The instruction should describe the *change*, not re-describe the whole image:
  "remove the background", "make the sky overcast", "add a red border".
- **Edits do not preserve the source resolution.** A 1024×1024 input can come back at
  1254×1254. If an exact size matters, say so in the instruction and check the result.
- As with generate: last stdout line is the path, `Read` it to show the result, and don't
  retry a named error.
