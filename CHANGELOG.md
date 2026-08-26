# Changelog

## 0.1.0 — unreleased

Initial release.

- `/genimage:generate` and `/genimage:edit` over `gpt-image-2` via `codex exec`, billed to
  the user's ChatGPT subscription.
- `/genimage:setup` and `/genimage:doctor` — prerequisite gating, read-only diagnosis.
- `scripts/ensure_codex.sh` finds codex under nvm, volta, asdf, fnm, and Homebrew roots, and
  distinguishes *shadowed by a Node version switch* (`CODEX_ON_OTHER_NODE`) from genuinely
  *absent* (`CODEX_NOT_INSTALLED`). Never installs without `--install`.
- Named error codes for stale token, rate limit, plan too low, and empty output, each with a
  stated remedy.
- 14-assertion test suite using a stub codex; no network, no subscription usage.
