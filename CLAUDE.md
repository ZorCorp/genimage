# genimage

Generates images with `gpt-image-2` through the Codex CLI, billed to the user's ChatGPT
subscription.

## Hard rules for anyone working on this repo

- **Never print or log the contents of `~/.codex/auth.json`.** It holds a live OAuth refresh
  token. `auth_mode` is safe to report; token values never are. `cmd_doctor` reads that file
  through a `json.load` that extracts exactly one key — keep it that way.
- **Never treat `codex login status` as proof of a working session.** It reports
  `Logged in using ChatGPT` against an expired refresh token. Gate 3 exists precisely
  because gates 1 and 2 both pass in that state; the only real check is a run that either
  succeeds or 401s. Any change that "optimises away" the mid-run classification reintroduces
  the bug this plugin was built to solve.
- **`find_off_path` tests presence, not runnability.** codex is `#!/usr/bin/env node`, so a
  copy under an inactive Node version cannot execute. Changing `[ -x ]` back to a `--version`
  probe silently turns `CODEX_ON_OTHER_NODE` into a false `CODEX_NOT_INSTALLED`.
- **`ensure_codex.sh` prints only the path on stdout.** All diagnostics go to stderr — callers
  do `CODEX=$(sh ensure_codex.sh)` and a stray stdout byte corrupts the path.
- **Never auto-install.** `--install` is opt-in because a global npm install is invasive.
- Always keep the "do not write any code, scripts, or other files" clause in the prompts sent
  to Codex. `-s workspace-write` grants file access, and without that clause Codex sometimes
  writes a *script that would generate the image* instead of the image.

<!-- BEGIN zorskill-release (managed by zorskill-dev) -->
## Releasing this plugin

This repo is a **ZorCorp marketplace plugin**, published via the `zorskill` marketplace.
Releases are deliberate and self-service — do **not** hand-edit the version or touch the
marketplace repo.

**To cut a release** (when a change is worth shipping to users):

    gh workflow run release.yml -f version=<x.y.z>    # semver, no leading "v"

That workflow bumps `.claude-plugin/plugin.json`, commits, and tags `v<x.y.z>`. The zorskill
marketplace's drift scanner then carries it in automatically within ~30 min (forward-only,
validated). You never edit `marketplace.json` or open the marketplace repo.

- Semver: **patch** for a fix, **minor** for a feature, **major** for a breaking change.
- Don't bump `plugin.json` by hand — the workflow owns it. A change without a release stays
  in this repo and never reaches users; run the workflow when you want it shipped.

**If Claude Code is assisting here:** after a shippable change is committed, remind the user
they can release with the `gh workflow run release.yml` command above and help them pick the
semver bump. Do not edit the version file or the marketplace directly.
<!-- END zorskill-release (managed by zorskill-dev) -->
