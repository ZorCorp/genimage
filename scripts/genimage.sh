#!/bin/sh
# genimage engine — thin wrapper over `codex exec`'s gpt-image-2 tool.
#
# Its whole reason to exist is centralising failure translation. Codex reports
# an expired ChatGPT OAuth token as a wall of `Failed to refresh token` /
# `HTTP 401` lines *in the middle of a run*, while `codex login status` still
# cheerfully prints "Logged in using ChatGPT". Nothing can pre-flight that, so
# every invocation funnels through here and the 401 is turned into one named,
# actionable error instead of a stack of raw transport noise.

set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

E_USAGE=2
E_NOT_LOGGED_IN=7
E_TOKEN_STALE=8
E_RATE_LIMITED=9
E_PLAN_TOO_LOW=10
E_NO_OUTPUT=11

log() { printf '%s\n' "$*" >&2; }
die() { log "$@"; exit "${2:-1}"; }

resolve_codex() {
    CODEX=$(sh "$HERE/ensure_codex.sh") || exit $?   # propagates 3/4/5/6
    [ -n "$CODEX" ] || die "CODEX_NOT_INSTALLED" 3
}

# Cheap pre-flight. Necessary, never sufficient — see the header.
require_login() {
    # Substring matching is a trap here: codex prints "Not logged in" when
    # logged out, and that CONTAINS "logged in". Test the negative first and
    # treat anything unrecognised as failure.
    _s=$("$CODEX" login status 2>&1 | tr '[:upper:]' '[:lower:]')
    case $_s in
        *"not logged in"*|*"no credentials"*) _ok=0 ;;
        *"logged in"*)                        _ok=1 ;;
        *)                                    _ok=0 ;;
    esac
    if [ "$_ok" -eq 0 ]; then
        log "CODEX_NOT_LOGGED_IN"
        log "Run:  codex login"
        log "A browser opens for ChatGPT OAuth. Image generation needs Plus or higher."
        exit $E_NOT_LOGGED_IN
    fi
}

# Translate a captured codex run into a named error. $1 = output file, $2 = exit status.
classify() {
    _out=$1; _st=$2
    if grep -qi "could not be refreshed\|unauthorized_unknown\|Could not parse your authentication token\|401 Unauthorized" "$_out"; then
        log "CODEX_TOKEN_STALE"
        log "Your ChatGPT OAuth token expired. \`codex login status\` does not detect this."
        log "Fix:  codex logout && codex login"
        exit $E_TOKEN_STALE
    fi
    if grep -qi "rate limit\|usage limit\|quota" "$_out"; then
        log "CODEX_RATE_LIMITED"
        log "Codex usage limit reached. This plugin uses your ChatGPT subscription,"
        log "so there is no API-key fallback — wait for the window to reset."
        grep -i "resets\|try again" "$_out" >&2 || true
        exit $E_RATE_LIMITED
    fi
    if grep -qi "not available on your plan\|requires ChatGPT Plus\|upgrade your plan" "$_out"; then
        log "CODEX_PLAN_TOO_LOW"
        log "Image generation requires ChatGPT Plus or higher."
        exit $E_PLAN_TOO_LOW
    fi
    [ "$_st" -eq 0 ] || { log "CODEX_FAILED (exit $_st) — raw output follows:"; tail -20 "$_out" >&2; exit "$_st"; }
}

# Codex occasionally saves under a slightly different name than asked.
# Prefer the exact path; otherwise take the newest PNG that appeared.
locate_output() {
    _want=$1; _dir=$2; _since=$3
    [ -f "$_want" ] && { printf '%s' "$_want"; return 0; }
    _found=$(find "$_dir" -maxdepth 1 -name '*.png' -newer "$_since" 2>/dev/null | head -1)
    [ -n "$_found" ] && { printf '%s' "$_found"; return 0; }
    return 1
}

run_codex() {
    _outdir=$1; _prompt=$2; shift 2
    _tmp=$(mktemp); _stamp=$(mktemp)
    # shellcheck disable=SC2064
    trap "rm -f '$_tmp' '$_stamp'" EXIT
    set +e
    # Extra flags go immediately after `exec`, never just before the prompt:
    # `-i` takes multiple values, so `-i IMG "prompt"` parses the prompt as a
    # second image path, leaving no positional argument and sending codex off
    # to read the prompt from stdin. A following flag terminates the list.
    "$CODEX" exec "$@" --skip-git-repo-check -s workspace-write -C "$_outdir" "$_prompt" >"$_tmp" 2>&1
    _st=$?
    set -e
    cat "$_tmp" >&2
    classify "$_tmp" "$_st"
    STAMP=$_stamp
}

cmd_doctor() {
    _rc=0
    printf 'codex binary   : '
    if C=$(sh "$HERE/ensure_codex.sh" 2>/dev/null); then
        printf '%s (%s)\n' "$C" "$("$C" --version 2>/dev/null || echo '?')"
    else
        printf 'MISSING or shadowed — run: sh %s\n' "$HERE/ensure_codex.sh"; _rc=1
        printf 'auth           : skipped\n'; return $_rc
    fi
    printf 'auth mode      : '
    if [ -f "$HOME/.codex/auth.json" ]; then
        # Never print token values — only the mode. Keys are secrets.
        python3 -c 'import json,sys;print(json.load(open(sys.argv[1])).get("auth_mode","?"))' \
            "$HOME/.codex/auth.json" 2>/dev/null || printf 'unreadable\n'
    else
        printf 'no auth.json\n'; _rc=1
    fi
    printf 'login status   : '
    "$C" login status 2>&1 | head -1
    printf 'token validity : cannot be pre-flighted — only a real run proves it\n'
    printf '                 (a 401 mid-run means CODEX_TOKEN_STALE: codex logout && codex login)\n'
    return $_rc
}

cmd_generate() {
    OUT=""; PROMPT=""
    while [ $# -gt 0 ]; do
        case $1 in
            --out) OUT=$2; shift 2 ;;
            --prompt) PROMPT=$2; shift 2 ;;
            *) die "unknown arg: $1" $E_USAGE ;;
        esac
    done
    [ -n "$OUT" ] && [ -n "$PROMPT" ] || die "usage: genimage.sh generate --out <path.png> --prompt <text>" $E_USAGE
    case $OUT in /*) ;; *) OUT="$PWD/$OUT" ;; esac
    DIR=$(dirname "$OUT"); mkdir -p "$DIR"
    resolve_codex; require_login
    run_codex "$DIR" "Use your image generation tool to create an image and save it as a PNG to the exact path $OUT. Do not write any code, scripts, or other files. Image description: $PROMPT"
    F=$(locate_output "$OUT" "$DIR" "$STAMP") || { log "NO_IMAGE_PRODUCED"; log "Codex ran without error but wrote no PNG in $DIR."; exit $E_NO_OUTPUT; }
    printf '%s\n' "$F"
}

cmd_edit() {
    IN=""; OUT=""; PROMPT=""
    while [ $# -gt 0 ]; do
        case $1 in
            --in) IN=$2; shift 2 ;;
            --out) OUT=$2; shift 2 ;;
            --prompt) PROMPT=$2; shift 2 ;;
            *) die "unknown arg: $1" $E_USAGE ;;
        esac
    done
    [ -n "$IN" ] && [ -n "$OUT" ] && [ -n "$PROMPT" ] || die "usage: genimage.sh edit --in <src> --out <path.png> --prompt <text>" $E_USAGE
    [ -f "$IN" ] || die "input image not found: $IN" $E_USAGE
    case $OUT in /*) ;; *) OUT="$PWD/$OUT" ;; esac
    DIR=$(dirname "$OUT"); mkdir -p "$DIR"
    resolve_codex; require_login
    run_codex "$DIR" "Use your image generation tool to edit the attached image and save the result as a PNG to the exact path $OUT. Do not write any code, scripts, or other files. Edit: $PROMPT" -i "$IN"
    F=$(locate_output "$OUT" "$DIR" "$STAMP") || { log "NO_IMAGE_PRODUCED"; exit $E_NO_OUTPUT; }
    printf '%s\n' "$F"
}

case "${1:-}" in
    doctor)   shift; cmd_doctor "$@" ;;
    generate) shift; cmd_generate "$@" ;;
    edit)     shift; cmd_edit "$@" ;;
    *) die "usage: genimage.sh {doctor|generate|edit} [args]" $E_USAGE ;;
esac
