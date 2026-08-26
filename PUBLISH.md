# Publishing genimage to ZorCorp/zorskill

The plugin source is complete at `~/Project/genimage/`. These steps only move it to GitHub
and register it in the marketplace.

**Follow `zorskill-dev`, not the zorskill README.** The README's "Adding a New Skill"
checklist (Steps 2–5: the Obsidian vault submodule, hand-editing `marketplace.json`,
hand-editing the README in five places) is stale and contradicted by `zorskill/CLAUDE.md`.
`marketplace.json` and the README Skills table are both tool-managed — hand-editing them
fails `/zorskill-dev:check`.

Access is already confirmed: `tommymci` is an active ZorCorp member with
`members_can_create_repositories`, and holds `admin` + `push` on `ZorCorp/zorskill`. No PR
or maintainer approval is needed.

---

## 1 · Create the empty repo

```bash
gh api orgs/ZorCorp/repos -X POST \
  -f name=genimage \
  -f description="Generate and edit images with gpt-image-2 via the Codex CLI, billed to your ChatGPT subscription" \
  -F private=false
```

Verify — it **must** be public, or `/zorskill-dev:check` errors:

```bash
gh api repos/ZorCorp/genimage --jq '.full_name + " private=" + (.private|tostring)'
# → ZorCorp/genimage private=false
```

## 2 · Register it in the marketplace

```
/zorskill-dev:new genimage --description "Generate and edit images from a text prompt with OpenAI's gpt-image-2, billed to your own ChatGPT subscription via the Codex CLI — no API key, no per-image charge. Detects a missing or Node-shadowed codex install, gates on login, and turns stale-token and quota failures into actionable errors."
```

> ⚠️ Set the **real** description here. `mcai-webapp` shipped with the scaffolder's
> placeholder and `TODO one-line description of mcai-webapp` is still live in the public
> zorskill Skills table today.

> ⚠️ The scaffolder writes skeleton `plugin.json` and `SKILL.md` files. **Ours are the real
> ones** — overwrite the skeletons in step 3, don't merge them.

## 3 · Fill the plugin repo

```bash
SRC=~/Project/genimage
DST=<submodule path from step 2>

rsync -av --exclude '.git' --exclude 'PUBLISH.md' "$SRC"/ "$DST"/
cd "$DST"
git add -A
git commit -m "feat: initial release — gpt-image-2 image generation via the Codex CLI"
git push origin HEAD:main
```

Sanity-check before pushing:

```bash
test -f .claude-plugin/plugin.json && jq -r '.name + " " + .version' .claude-plugin/plugin.json
grep -c 'zorskill-release' CLAUDE.md      # must be exactly 2 (BEGIN + END)
ls commands/                              # doctor edit generate setup
sh -n scripts/ensure_codex.sh && sh -n scripts/genimage.sh && echo "scripts parse"
sh tests/run.sh                           # must print "14 passed, 0 failed"
```

## 4 · Commit the marketplace side

```bash
cd <your zorskill clone>    # ~/.claude/plugins/marketplaces/zorskill is a working clone
git add .gitmodules plugins/genimage .claude-plugin/marketplace.json README.md
git commit -m "feat: add genimage"
git push origin main
```

## 5 · Cut the release

From the **plugin** repo:

```bash
gh workflow run release.yml -f version=0.1.0
```

The workflow bumps `plugin.json`, commits `chore: release v0.1.0`, and tags `v0.1.0`. The
drift scanner carries it into the marketplace within ~30 min, or skip the wait with:

```
/zorskill-dev:release genimage 0.1.0
```

## 6 · Verify

```
/zorskill-dev:check
```

Then from a clean machine:

```
/plugin marketplace add ZorCorp/zorskill
/plugin install genimage
/genimage:doctor
```

---

## Pre-flight status

| Check | State |
|---|---|
| `sh tests/run.sh` | ✅ 14 passed, 0 failed |
| Live generate through `scripts/genimage.sh` | ✅ verified — real 1024×1024 PNG |
| `doctor` against the real install | ✅ reports binary, `auth_mode=chatgpt`, login |
| `grep -c zorskill-release CLAUDE.md` | ✅ 2 |
| Repo created / pushed | ❌ not done — steps 1–6 above |

## Note on commits

Do not add `Co-Authored-By` trailers. The zorskill README's example commit carries one; skip it.
