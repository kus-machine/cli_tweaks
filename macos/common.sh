#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# cli_tweaks - shared helpers for the macOS installer and uninstaller.
#
# The macOS twin of Ubuntu24/scripts/common.sh: same manifest, same pristine
# store, same rules (CLAUDE.md golden rules 5, 5a, 7).
#
#   $STATE_DIR/install-manifest.json   what we did
#   $STATE_DIR/pristine/               byte-for-byte copies of YOUR original
#                                      dotfiles, captured on the FIRST install
#                                      and never overwritten afterwards
#   $STATE_DIR/edited/                 a file you changed by hand after we
#                                      deployed it, saved before a re-install
#                                      writes over it
#
# A separate file rather than Ubuntu's, on purpose: that one is apt/dpkg and
# GNU coreutils (`date -Is` is an error with macOS's date), and it cannot be
# tested here. This one must run under macOS's own /bin/bash, which is 3.2:
# no `mapfile`, no `${var,,}`, and an empty array is "unbound" under `set -u`
# -- hence the ${#arr[@]} checks before every "${arr[@]}".
# ---------------------------------------------------------------------------

set -euo pipefail

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/cli_tweaks"
MANIFEST="$STATE_DIR/install-manifest.json"
PRISTINE_DIR="$STATE_DIR/pristine"
EDITED_DIR="$STATE_DIR/edited"

# --- pretty output ---------------------------------------------------------

info()  { printf '\033[36m==>\033[0m %s\n' "$*"; }
ok()    { printf '\033[32m  ok\033[0m %s\n' "$*"; }
warn()  { printf '\033[33m  !!\033[0m %s\n' "$*" >&2; }
die()   { printf '\033[31merror:\033[0m %s\n' "$*" >&2; exit 1; }

# Inside a macos/try.sh shell XDG_CONFIG_HOME and bat's cache point at a
# throwaway folder: an install from there would build bat's theme cache where
# it is deleted on exit, and look for configs in the wrong place.
if [[ -n "${CLI_TWEAKS_TRY-}" ]]; then
    die "this is a macos/try.sh trial shell - type exit first, then run this from a normal terminal"
fi

now_iso()   { date +%Y-%m-%dT%H:%M:%S%z; }
now_stamp() { date +%Y%m%d_%H%M%S; }
sha_of()    { shasum -a 256 "$1" | awk '{ print $1 }'; }

# --- prerequisites ---------------------------------------------------------

# jq reads and writes the manifest. macOS 15 ships /usr/bin/jq; on an older
# macOS it comes from Homebrew. Like on Ubuntu, a jq we had to install is
# recorded as ours right after the manifest exists.
CT_JQ_BOOTSTRAPPED=0
ensure_jq() {
    command -v jq >/dev/null 2>&1 && return 0
    command -v brew >/dev/null 2>&1 ||
        die "jq is needed to track what this installer changes, and neither jq nor Homebrew is installed (https://brew.sh)"
    info "installing jq (needed to track what this installer changes)"
    brew install jq
    CT_JQ_BOOTSTRAPPED=1
}

# --- manifest --------------------------------------------------------------

manifest_init() {
    ensure_jq
    mkdir -p "$STATE_DIR" "$PRISTINE_DIR"
    if [[ ! -f "$MANIFEST" ]]; then
        # temp file + mv: an interrupted write must not leave an empty
        # manifest behind (it would read as "nothing recorded").
        local tmp
        tmp="$(mktemp)"
        jq -n --arg now "$(now_iso)" '{
            version:    1,
            platform:   "macos",
            created_at: $now,
            updated_at: $now,
            files:      [],
            packages:   []
        }' > "$tmp"
        mv "$tmp" "$MANIFEST"
    fi
    manifest_check
    if [[ $CT_JQ_BOOTSTRAPPED -eq 1 ]]; then
        CT_JQ_BOOTSTRAPPED=0
        manifest_has packages jq ||
            manifest_add packages '{"id": "jq", "manager": "brew", "preexisting": false}'
    fi
}

# manifest_check -- die on a manifest that is not ours or not whole, rather
# than treat it as empty (and then record or revert nothing, silently).
manifest_check() {
    jq -e '.version and (.files | type == "array") and (.packages | type == "array")' \
        "$MANIFEST" >/dev/null 2>&1 ||
        die "the manifest is damaged: $MANIFEST - look at it before running anything else"
}

# manifest_remove <key> <id>...  -- drop the entries with these .id values.
manifest_remove() {
    local key="$1" tmp
    shift
    [[ $# -gt 0 ]] || return 0
    tmp="$(mktemp)"
    jq --arg key "$key" --arg now "$(now_iso)" \
       --argjson ids "$(printf '%s\n' "$@" | jq -R . | jq -s .)" '
        .updated_at = $now
        | .[$key] = [(.[$key] // [])[] | select(.id as $id | $ids | index($id) | not)]
    ' "$MANIFEST" > "$tmp"
    mv "$tmp" "$MANIFEST"
}

# manifest_add <key> <json-object>
# Idempotent: an entry with the same .id replaces the previous one.
manifest_add() {
    local key="$1" obj="$2" tmp
    manifest_init
    tmp="$(mktemp)"
    jq --arg key "$key" --argjson obj "$obj" --arg now "$(now_iso)" '
        .updated_at = $now
        | .[$key] = ((.[$key] // []) | map(select(.id != $obj.id)) + [$obj])
    ' "$MANIFEST" > "$tmp"
    mv "$tmp" "$MANIFEST"
}

# manifest_has <key> <id>  -- true if an entry with that .id is already recorded.
manifest_has() {
    [[ -f "$MANIFEST" ]] &&
        jq -e --arg key "$1" --arg id "$2" \
            '(.[$key] // [])[] | select(.id == $id)' "$MANIFEST" >/dev/null 2>&1
}

# --- files -----------------------------------------------------------------

# deploy_file <src> <dst>
#
# Captures <dst> into the pristine store the first time we ever touch it, then
# installs <src> over it. Re-runs do NOT capture again: the pristine copy
# already holds your original, and what is in place now is our own deploy.
#
# Each entry also remembers the checksum of what we deployed. If the file in
# place matches neither that nor the new <src>, you edited it by hand since --
# it is saved to $EDITED_DIR before being replaced, and you are told.
deploy_file() {
    local src="$1" dst="$2"
    local rel flat pristine deployed_sha current_sha keep

    [[ -f "$src" ]] || die "source config missing: $src"
    manifest_init

    # A symlinked dotfile is somebody's dotfiles setup (stow, chezmoi, another
    # repo). `install` would replace the link with a plain file and uninstall
    # could only give a plain file back -- so do not touch it.
    if [[ -L "$dst" ]] && ! manifest_has files "$dst"; then
        die "$dst is a symlink (to $(readlink "$dst")) - not replacing it. Remove the link yourself if cli_tweaks should manage this file."
    fi

    # Stable, collision-free name for the pristine copy: the path relative to
    # $HOME with slashes flattened, e.g. .config_wezterm_wezterm.lua
    rel="${dst#"$HOME/"}"
    flat="${rel//\//_}"
    pristine="$PRISTINE_DIR/$flat"

    # Have we recorded this path before? If so, keep the pristine value exactly
    # as first recorded -- including a recorded "there was nothing here". Going
    # by "does the file exist" instead would, on the second run, capture OUR
    # OWN deployed config as if it were the user's original.
    if manifest_has files "$dst"; then
        pristine="$(jq -r --arg id "$dst" \
            '.files[] | select(.id == $id) | (.pristine // "")' "$MANIFEST")"
        deployed_sha="$(jq -r --arg id "$dst" \
            '.files[] | select(.id == $id) | (.deployed_sha // "")' "$MANIFEST")"
        if [[ -f "$dst" && -n "$deployed_sha" ]]; then
            current_sha="$(sha_of "$dst")"
            if [[ "$current_sha" != "$deployed_sha" ]] && ! cmp -s "$dst" "$src"; then
                keep="$EDITED_DIR/$flat.$(now_stamp)"
                mkdir -p "$EDITED_DIR"
                cp -p "$dst" "$keep"
                warn "$dst was edited by hand since the last install -"
                warn "  your version is saved as $keep"
            fi
        fi
    elif [[ -e "$dst" && -f "$pristine" ]]; then
        # Not in the manifest, but the pristine store already has this file:
        # an uninstall --full ran (it drops the manifest, keeps the store) and
        # you are installing again. Never overwrite the store's copy -- unless
        # the file has changed since, then THAT is your newer original, and
        # the old copy is kept beside it.
        # (A file identical to the repo's is our own deploy, not an original.)
        if ! cmp -s "$dst" "$pristine" && ! cmp -s "$dst" "$src"; then
            mv "$pristine" "${pristine}.prev.$(now_stamp)"
            cp -p "$dst" "$pristine"
            info "captured changed original $dst -> $pristine (older copy kept as .prev.*)"
        fi
    elif [[ -e "$dst" ]]; then
        cp -p "$dst" "$pristine"
        info "captured original $dst -> $pristine"
    else
        # Nothing was there: record that, so uninstall removes our file rather
        # than restoring a file that never existed.
        pristine=""
    fi

    # Record BEFORE installing (CLAUDE.md rule 5a): interrupted after this
    # line, the next run finds the entry and keeps the pristine value; the
    # other way round it would capture OUR file as your original.
    manifest_add files "$(jq -n --arg id "$dst" --arg p "$pristine" --arg sha "$(sha_of "$src")" \
        '{id: $id, pristine: (if $p == "" then null else $p end), deployed_sha: $sha}')"
    mkdir -p "$(dirname "$dst")"
    install -m 644 "$src" "$dst"
    ok "$dst"
}

# --- bat -------------------------------------------------------------------

# bat_refresh_theme_cache
#
# bat only sees the themes in ~/.config/bat/themes after `bat cache --build`.
# When none is left there (after uninstall), clear the cache instead, so bat
# is back on its built-in themes exactly as before.
bat_refresh_theme_cache() {
    local dir
    if ! command -v bat >/dev/null 2>&1; then
        warn "bat is not installed - its theme cache was not rebuilt"
        warn "  (./install.sh --packages, then --configs again)"
        return 0
    fi
    dir="$(bat --config-dir)/themes"
    if compgen -G "$dir/*.tmTheme" >/dev/null; then
        bat cache --build >/dev/null && ok "bat theme cache rebuilt"
    else
        bat cache --clear >/dev/null && ok "bat theme cache cleared"
    fi
}

# --- reminders -------------------------------------------------------------

# ssh_reminder
#
# ~/.ssh/config is private (hosts, users, keys), so no installer writes to it.
# What we can do is remind: `ssh -G` prints the settings a host would get,
# without connecting and without showing the file. While ServerAliveInterval
# is 0 (ssh's default), a session to a machine that gets switched off hangs
# the terminal for good -- docs/SSH.md says which lines fix it and where.
ssh_reminder() {
    local alive
    command -v ssh >/dev/null 2>&1 || return 0
    alive="$(ssh -G localhost 2>/dev/null | awk '$1 == "serveraliveinterval" { print $2 }')" || return 0
    [[ "$alive" == 0 ]] || return 0
    echo
    warn "do not forget your SSH settings! (by hand - no installer touches ~/.ssh/config)"
    warn "  right now a session hangs for good when the other side goes away."
    warn "  what to add, and where:  $1"
}

# --- Homebrew --------------------------------------------------------------

need_brew() {
    command -v brew >/dev/null 2>&1 ||
        die "Homebrew is not installed - see https://brew.sh, then run this again"
}

# brew_installed <formula|cask> <name>
brew_installed() {
    brew list "--$1" --versions "$2" >/dev/null 2>&1
}

# Installing a formula can upgrade its dependencies (less -> ncurses, pcre2),
# and Homebrew then goes on to upgrade or reinstall every OTHER outdated
# formula that uses them (tmux, ffmpeg, opencv, qt ...). None of that is ours,
# none of it could be reverted, so that second step is switched off; the
# dependencies of what we install are still brought up to date.
export HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1

# brew_install_tracked <formula|cask> <name>...
#
# Records whether each package was ALREADY present, so the uninstaller removes
# only what we actually added. One package at a time: when an install fails,
# its record is taken back, so a package that never arrived is not "ours"
# (you may install it yourself later, and --full must not remove that).
#
# "Present now" must not overwrite an earlier record (rule 5a): on a re-run, a
# package WE installed last time is installed now too, and recording it as
# preexisting would mean uninstall --full never removes it. So an installed
# package keeps whatever the manifest already says; only one we are about to
# install right now is recorded as ours -- and recorded BEFORE installing.
brew_install_tracked() {
    local kind="$1" manager pkg
    local present=()
    shift
    need_brew
    manifest_init
    manager=brew
    [[ "$kind" == cask ]] && manager=brew-cask

    for pkg in "$@"; do
        if brew_installed "$kind" "$pkg"; then
            present+=("$pkg")
            manifest_has packages "$pkg" ||
                manifest_add packages "$(jq -n --arg id "$pkg" --arg m "$manager" \
                    '{id: $id, manager: $m, preexisting: true}')"
            continue
        fi
        manifest_add packages "$(jq -n --arg id "$pkg" --arg m "$manager" \
            '{id: $id, manager: $m, preexisting: false}')"
        info "brew install --$kind $pkg"
        if ! brew install "--$kind" "$pkg"; then
            brew_installed "$kind" "$pkg" || manifest_remove packages "$pkg"
            die "brew could not install $pkg - fix that (see brew's message above) and run this again"
        fi
    done

    if [[ ${#present[@]} -gt 0 ]]; then
        ok "already present: ${present[*]}"
    fi
}
