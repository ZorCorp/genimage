#!/bin/sh
# Print the path of a usable Codex CLI. Never installs without --install.
#
# Everything printed to stdout is the interpreter path — diagnostics go to
# stderr, so callers can safely do: CODEX=$(sh ensure_codex.sh)
#
# The interesting case is a codex that IS installed but is NOT on PATH.
# `npm i -g` under nvm/volta/asdf writes into the *active Node version's*
# bin directory, so switching Node versions makes codex vanish from PATH
# while remaining perfectly installed. Reporting that as "not installed"
# sends the user into a pointless reinstall that lands in the same trap,
# so it gets its own exit code and its own remedy.

set -eu

E_NOT_INSTALLED=3
E_OTHER_NODE=4
E_INSTALL_FAILED=5
E_NO_NPM=6

log() { printf '%s\n' "$*" >&2; }

usable() {
    [ -x "$1" ] || return 1
    # Probe inside $( ) — anything a version-manager shim writes to stdout
    # (a banner, a "Now using node vX" notice) would otherwise be glued onto
    # the front of the path we print. Discard both streams; only the exit
    # status matters. stdin from /dev/null because this script often runs
    # with no TTY, and a wrapper that reads stdin would hang forever.
    "$1" --version </dev/null >/dev/null 2>&1
}

# codex on PATH — the normal case.
find_on_path() {
    command -v codex 2>/dev/null || return 1
}

# codex installed under some *other* toolchain root. Ordered most- to
# least-likely; globs that match nothing expand to themselves, hence -x.
#
# Presence, NOT runnability, is the test here. codex ships as a
# `#!/usr/bin/env node` script, so a copy belonging to an inactive Node
# version cannot execute — that is exactly the situation being diagnosed.
# Requiring it to run would misreport an installed-but-shadowed codex as
# missing, which is the trap this whole function exists to catch.
find_off_path() {
    for c in "$HOME"/.nvm/versions/node/*/bin/codex \
             "$HOME"/.volta/bin/codex \
             "$HOME"/.asdf/installs/nodejs/*/bin/codex \
             "$HOME"/.local/share/fnm/node-versions/*/installation/bin/codex \
             /opt/homebrew/bin/codex \
             /usr/local/bin/codex
    do
        [ -x "$c" ] && { printf '%s' "$c"; return 0; }
    done
    return 1
}

install_codex() {
    command -v npm >/dev/null 2>&1 || {
        log "npm not found — install Node 18+ first (https://nodejs.org), then retry."
        exit $E_NO_NPM
    }
    log "Installing @openai/codex globally via npm…"
    npm i -g @openai/codex >&2 || { log "npm install failed."; exit $E_INSTALL_FAILED; }
    # Re-resolve: on nvm the fresh binary may not be hashed into this shell yet.
    hash -r 2>/dev/null || true
    c=$(find_on_path || find_off_path) || { log "installed, but no usable codex found."; exit $E_INSTALL_FAILED; }
    printf '%s' "$c"
}

want_install=0
[ "${1:-}" = "--install" ] && want_install=1

if c=$(find_on_path) && usable "$c"; then
    printf '%s' "$c"
    exit 0
fi

if c=$(find_off_path); then
    if [ "$want_install" -eq 1 ]; then
        # Already installed — reinstalling on the active toolchain is the fix.
        install_codex
        exit 0
    fi
    log "CODEX_ON_OTHER_NODE"
    log "codex is installed at: $c"
    log "…but it is not on your PATH — that toolchain is not the active one."
    case "$c" in
        */.nvm/versions/node/*)
            ver=${c#*/.nvm/versions/node/}; ver=${ver%%/*}
            log "Activate it with:                nvm use $ver" ;;
        *)  log "Add its directory to PATH, or:" ;;
    esac
    log "or reinstall on the active toolchain: npm i -g @openai/codex"
    exit $E_OTHER_NODE
fi

if [ "$want_install" -eq 1 ]; then
    install_codex
    exit 0
fi

log "CODEX_NOT_INSTALLED"
log "The Codex CLI is required. Install it with:  npm i -g @openai/codex"
log "(requires Node 18+). Then run /genimage:setup"
exit $E_NOT_INSTALLED
