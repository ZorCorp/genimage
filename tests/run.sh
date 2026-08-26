#!/bin/sh
# Test the gates. No network, no Codex usage — a stub `codex` on PATH stands in
# for the real one, which is what lets the 401 / quota / plan paths be tested
# without needing an actually-broken account.
set -u
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
PASS=0; FAIL=0
ok()   { PASS=$((PASS+1)); printf '  ok   %s\n' "$1"; }
no()   { FAIL=$((FAIL+1)); printf '  FAIL %s\n' "$1"; [ $# -gt 1 ] && printf '       %s\n' "$2"; }

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

# A fake codex whose `exec` behaviour is chosen by $STUB_MODE.
make_stub() {
    mkdir -p "$TMP/bin"
    cat > "$TMP/bin/codex" <<'STUB'
#!/bin/sh
case "$1" in
  --version) echo "codex-cli 0.0.0-stub"; exit 0 ;;
  login) echo "${STUB_LOGIN:-Logged in using ChatGPT}"; exit 0 ;;
  exec)
    case "${STUB_MODE:-ok}" in
      stale) echo 'ERROR codex_login::auth::manager: Failed to refresh token'
             echo 'HTTP 401: {"error":{"code":"unauthorized_unknown"}}'; exit 1 ;;
      quota) echo 'You have hit your usage limit. Resets at 2026-08-27T00:00Z'; exit 1 ;;
      plan)  echo 'Image generation is not available on your plan'; exit 1 ;;
      empty) echo 'Done, but I wrote nothing.'; exit 0 ;;
      ok)    for a in "$@"; do case "$a" in *.png) : ;; esac; done
             p=$(printf '%s\n' "$@" | grep -o '/[^ ]*\.png' | head -1)
             [ -n "$p" ] && printf 'stub' > "$p"; echo "saved $p"; exit 0 ;;
    esac ;;
esac
exit 0
STUB
    chmod +x "$TMP/bin/codex"
}
make_stub

# --- gate 1 -----------------------------------------------------------------
out=$(sh "$ROOT/scripts/ensure_codex.sh" 2>/dev/null); st=$?
if [ $st -eq 0 ] && [ -x "$out" ]; then ok "ensure_codex finds codex on PATH"
else no "ensure_codex finds codex on PATH" "exit=$st out=$out"; fi

# stdout must carry the path and NOTHING else — callers use $( ).
if [ "$(printf '%s' "$out" | wc -l | tr -d ' ')" = "0" ]; then ok "ensure_codex stdout is a bare path"
else no "ensure_codex stdout is a bare path" "got multiline output"; fi

# installed-but-shadowed must NOT be reported as missing
fake=$TMP/home; mkdir -p "$fake/.nvm/versions/node/v20.0.0/bin"
cp "$TMP/bin/codex" "$fake/.nvm/versions/node/v20.0.0/bin/codex"
out=$(env PATH=/usr/bin:/bin HOME="$fake" sh "$ROOT/scripts/ensure_codex.sh" 2>&1); st=$?
if [ $st -eq 4 ] && printf '%s' "$out" | grep -q CODEX_ON_OTHER_NODE; then ok "shadowed codex -> CODEX_ON_OTHER_NODE (exit 4)"
else no "shadowed codex -> CODEX_ON_OTHER_NODE" "exit=$st"; fi
if printf '%s' "$out" | grep -q "nvm use v20.0.0"; then ok "CODEX_ON_OTHER_NODE names the exact version"
else no "CODEX_ON_OTHER_NODE names the exact version"; fi

# genuinely absent
empty=$TMP/empty; mkdir -p "$empty"
out=$(env PATH=/usr/bin:/bin HOME="$empty" sh "$ROOT/scripts/ensure_codex.sh" 2>&1); st=$?
if [ $st -eq 3 ] && printf '%s' "$out" | grep -q CODEX_NOT_INSTALLED; then ok "absent codex -> CODEX_NOT_INSTALLED (exit 3)"
else no "absent codex -> CODEX_NOT_INSTALLED" "exit=$st"; fi

# never installs without --install
if ! printf '%s' "$out" | grep -qi "installing"; then ok "gate never auto-installs"
else no "gate never auto-installs"; fi

# --- gate 2 -----------------------------------------------------------------
out=$(env PATH="$TMP/bin:/usr/bin:/bin" STUB_LOGIN="Not logged in" \
      sh "$ROOT/scripts/genimage.sh" generate --out "$TMP/a.png" --prompt x 2>&1); st=$?
if [ $st -eq 7 ] && printf '%s' "$out" | grep -q CODEX_NOT_LOGGED_IN; then ok "logged out -> CODEX_NOT_LOGGED_IN (exit 7)"
else no "logged out -> CODEX_NOT_LOGGED_IN" "exit=$st"; fi

# --- gate 3: the one login-status cannot catch ------------------------------
out=$(env PATH="$TMP/bin:/usr/bin:/bin" STUB_MODE=stale \
      sh "$ROOT/scripts/genimage.sh" generate --out "$TMP/b.png" --prompt x 2>&1); st=$?
if [ $st -eq 8 ] && printf '%s' "$out" | grep -q CODEX_TOKEN_STALE; then ok "401 mid-run -> CODEX_TOKEN_STALE (exit 8)"
else no "401 mid-run -> CODEX_TOKEN_STALE" "exit=$st"; fi
if printf '%s' "$out" | grep -q "codex logout && codex login"; then ok "CODEX_TOKEN_STALE states the fix"
else no "CODEX_TOKEN_STALE states the fix"; fi

for mode in quota:9:CODEX_RATE_LIMITED plan:10:CODEX_PLAN_TOO_LOW empty:11:NO_IMAGE_PRODUCED; do
    m=${mode%%:*}; rest=${mode#*:}; want=${rest%%:*}; code=${rest#*:}
    out=$(env PATH="$TMP/bin:/usr/bin:/bin" STUB_MODE="$m" \
          sh "$ROOT/scripts/genimage.sh" generate --out "$TMP/$m.png" --prompt x 2>&1); st=$?
    if [ $st -eq "$want" ] && printf '%s' "$out" | grep -q "$code"; then ok "$m -> $code (exit $want)"
    else no "$m -> $code" "exit=$st"; fi
done

# --- happy path -------------------------------------------------------------
out=$(env PATH="$TMP/bin:/usr/bin:/bin" STUB_MODE=ok \
      sh "$ROOT/scripts/genimage.sh" generate --out "$TMP/good.png" --prompt x 2>/dev/null); st=$?
last=$(printf '%s\n' "$out" | tail -1)
if [ $st -eq 0 ] && [ "$last" = "$TMP/good.png" ]; then ok "success prints the path as the last stdout line"
else no "success prints the path as the last stdout line" "exit=$st last=$last"; fi

# --- secrets ----------------------------------------------------------------
out=$(env PATH="$TMP/bin:/usr/bin:/bin" sh "$ROOT/scripts/genimage.sh" doctor 2>&1)
if ! printf '%s' "$out" | grep -qi "access_token\|refresh_token\|id_token\|eyJ"; then ok "doctor leaks no token material"
else no "doctor leaks no token material"; fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
