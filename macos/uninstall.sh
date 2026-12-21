#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# cli_tweaks - macOS uninstaller / return-to-default.
#
# Reverts what install.sh did, driven by the manifest it wrote, so it NEVER
# removes anything that was already on the machine before you ran the installer.
#
# Two modes (mirrors Ubuntu24/uninstall.sh and windows/uninstall.ps1):
#   --configs   Restore your original dotfiles only. Leaves every tool
#               installed. This is the "make my shell normal again" button.
#   --full      --configs, PLUS `brew uninstall` the formulae and casks WE
#               installed (never the ones flagged pre-existing). Libraries
#               Homebrew pulled in for them (ncurses, pcre2 ...) stay: only
#               `brew autoremove` would take those, and that removes every
#               orphan on the machine, not just ours.
#
# --dry-run prints what would happen and changes nothing.
# Safe to repeat: files are restored with cp from the pristine store, which is
# never emptied.
# ---------------------------------------------------------------------------
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=macos/common.sh
source "$ROOT_DIR/common.sh"

DRY_RUN=0
ASSUME_YES=0
MODE=""

usage() {
cat <<EOF
cli_tweaks - macOS uninstaller

Usage:
  ./uninstall.sh --configs [--dry-run]
  ./uninstall.sh --full    [--dry-run]

Options:
  --configs   Restore the original ~/.zshrc / ~/.tmux.conf / starship.toml /
              wezterm.lua from the pristine copies taken on first install;
              files that had no original are removed. Tools stay installed.
  --full      Everything --configs does, plus brew-uninstall the formulae and
              casks (WezTerm, the font) that THIS installer added. Anything
              that was already present is left untouched. Homebrew itself
              refuses to remove a formula another one still needs - such a
              package stays, and stays recorded. You confirm the list first.
  --dry-run   Show what would change; touch nothing.
  --yes       Do not ask before removing packages.
  --help      Show this help.

Manifest:  $MANIFEST
Pristine:  $PRISTINE_DIR
EOF
}

[[ $# -eq 0 ]] && { usage; exit 1; }

for arg in "$@"; do
    case "$arg" in
        --configs)  MODE="configs" ;;
        --full)     MODE="full"    ;;
        --dry-run)  DRY_RUN=1      ;;
        --yes|-y)   ASSUME_YES=1   ;;
        --help|-h)  usage; exit 0  ;;
        *) echo "Unknown option: $arg" >&2; echo >&2; usage >&2; exit 1 ;;
    esac
done

[[ -n "$MODE" ]] || { echo "Pick --configs or --full." >&2; exit 1; }

run() {
    if [[ $DRY_RUN -eq 1 ]]; then
        printf '\033[35m  would:\033[0m %s\n' "$*"
    else
        "$@"
    fi
}

# prune_empty_dirs <dir>...
#
# rmdir each <dir> and then its parents while they are empty, stopping at
# $HOME. A directory that still holds anything (yours, or another tool's)
# stays. A .DS_Store that Finder dropped there counts as "anything".
prune_empty_dirs() {
    local d
    for d in "$@"; do
        while [[ "$d" == "$HOME"/* && -d "$d" ]]; do
            # The XDG base dirs stay even when empty: other programs expect them.
            case "$d" in
                "$HOME/.config"|"$HOME/.local"|"$HOME/.local/share"|"$HOME/.cache") break ;;
            esac
            [[ -z "$(ls -A -- "$d" 2>/dev/null)" ]] || break
            echo "  remove empty dir: $d"
            [[ $DRY_RUN -eq 1 ]] && break
            rmdir -- "$d" 2>/dev/null || break
            d="$(dirname -- "$d")"
        done
    done
}

if [[ ! -f "$MANIFEST" && -d "$PRISTINE_DIR" ]]; then
    # --full drops the manifest but keeps the pristine store, so this is what a
    # second --full (or --configs after --full) sees. Nothing left to revert.
    ok "nothing to revert - no manifest (already uninstalled?)"
    echo "   pristine copies of your originals are still in $PRISTINE_DIR"
    exit 0
fi

if [[ ! -f "$MANIFEST" ]]; then
    warn "no manifest at $MANIFEST"
    echo "This uninstaller only reverts what install.sh recorded, so it will not"
    echo "guess. Nothing was changed."
    exit 1
fi

# Never install anything from an uninstaller (and certainly not in a dry run).
command -v jq >/dev/null 2>&1 || die "jq is needed to read the manifest and is not installed"
manifest_check
info "loaded manifest: $(jq -r '"\(.files|length) files, \(.packages|length) packages"' "$MANIFEST")"
[[ $DRY_RUN -eq 1 ]] && warn "dry run - nothing will be changed"

# --- 1. restore config files ----------------------------------------------

info "restoring configuration files"
# Remember whether bat themes are among them: bat needs its cache refreshed
# once they are gone, or it keeps listing them.
bat_themes_touched=0
jq -e '.files[] | select(.id | test("/bat/themes/"))' "$MANIFEST" >/dev/null 2>&1 &&
    bat_themes_touched=1
# keep_if_edited <path> <pristine|""> <deployed_sha|"">
#
# The file in place is about to be replaced or removed. If it is neither what
# we deployed nor the original, you (or another installer, appending a line)
# changed it since -- save that version first.
keep_if_edited() {
    local path="$1" pristine="$2" sha="$3" keep
    [[ -f "$path" && -n "$sha" && "$sha" != null ]] || return 0
    [[ "$(sha_of "$path")" == "$sha" ]] && return 0
    [[ -n "$pristine" && -f "$pristine" ]] && cmp -s "$path" "$pristine" && return 0
    keep="$EDITED_DIR/$(basename -- "$path").$(now_stamp)"
    warn "$path was changed since the install - keeping that version as"
    warn "  $keep"
    run mkdir -p "$EDITED_DIR"
    run cp -p "$path" "$keep"
}

file_dirs=()
reverted=()     # entries done with: dropped from the manifest afterwards
while IFS=$'\t' read -r path pristine sha; do
    [[ -n "$path" ]] || continue
    [[ "$pristine" == "null" ]] && pristine=""
    if [[ -z "$pristine" || -f "$pristine" ]]; then
        keep_if_edited "$path" "$pristine" "$sha"
        reverted+=("$path")
    fi
    if [[ "$pristine" == "null" || -z "$pristine" ]]; then
        # There was no file here before we installed - remove ours.
        if [[ -e "$path" ]]; then
            echo "  remove (had no original): $path"
            run rm -f "$path"
        fi
    elif [[ -f "$pristine" ]]; then
        if cmp -s "$pristine" "$path"; then
            echo "  already the original: $path"
        else
            echo "  restore: $pristine -> $path"
            # The parent may be gone (you deleted ~/.config/foo by hand);
            # without it cp fails and set -e would stop the uninstall halfway.
            run mkdir -p "$(dirname -- "$path")"
            run cp -p "$pristine" "$path"
        fi
    else
        warn "pristine copy missing for $path (expected $pristine) - leaving as is"
    fi
    file_dirs+=("$(dirname -- "$path")")
done < <(jq -r '.files[] | [.id, (.pristine // "null"), (.deployed_sha // "null")] | @tsv' "$MANIFEST")
if [[ ${#file_dirs[@]} -gt 0 ]]; then
    prune_empty_dirs "${file_dirs[@]}"
fi

# A reverted file is no longer ours: drop its entry, so a second uninstall
# (weeks later, after you have edited the restored file) leaves it alone, and
# a re-install captures the file afresh instead of calling it "edited".
# The pristine store keeps its copies either way.
if [[ $DRY_RUN -eq 0 && ${#reverted[@]} -gt 0 ]]; then
    manifest_remove files "${reverted[@]}"
fi

if [[ $bat_themes_touched -eq 1 ]]; then
    if [[ $DRY_RUN -eq 1 ]]; then
        printf '\033[35m  would:\033[0m %s\n' "refresh bat's theme cache"
    else
        bat_refresh_theme_cache
    fi
fi

if [[ "$MODE" == "configs" ]]; then
    echo
    ok "configs reverted. Open a new terminal window (or run: exec zsh)."
    echo "   Tools are still installed. Use --full to remove them too."
    exit 0
fi

# --- 2. Homebrew packages --------------------------------------------------
#
# Only entries recorded with preexisting == false. Never `brew autoremove`,
# never --ignore-dependencies: when another formula needs one of ours,
# `brew uninstall` refuses, and that package stays installed AND recorded, so
# a later --full can still take it.

info "removing Homebrew packages we installed"
ours=()
while IFS=$'\t' read -r id manager; do
    [[ -n "$id" ]] || continue
    kind=formula
    [[ "$manager" == brew-cask ]] && kind=cask
    if brew_installed "$kind" "$id"; then
        ours+=("$kind:$id")
    fi
done < <(jq -r '.packages[] | select(.preexisting == false) | [.id, .manager] | @tsv' "$MANIFEST")

left=()     # ours, but still installed when we are done -- stays in the manifest
if [[ ${#ours[@]} -eq 0 ]]; then
    echo "  (none - every package was already present before install, or is gone)"
else
    echo "  ours: ${ours[*]}"
    go=1
    if [[ $DRY_RUN -eq 0 && $ASSUME_YES -eq 0 ]]; then
        if [[ -t 0 ]]; then
            read -r -p "  brew uninstall these ${#ours[@]} packages? [y/N] " answer
            [[ "$answer" == [yY]* ]] || go=0
        else
            # nobody to ask (a pipe, a script): removing software needs a yes
            warn "not a terminal - pass --yes to remove packages without being asked"
            go=0
        fi
    fi
    for entry in "${ours[@]}"; do
        kind="${entry%%:*}" id="${entry#*:}"
        if [[ $go -eq 0 ]]; then
            left+=("$id")
        elif [[ $DRY_RUN -eq 1 ]]; then
            run brew uninstall "--$kind" "$id"
        elif ! brew uninstall "--$kind" "$id"; then
            warn "keeping $id: Homebrew would not remove it (something still needs it?)"
            left+=("$id")
        fi
    done
    [[ $go -eq 1 ]] || warn "packages left installed"
fi

# --- 3. manifest + pristine store ------------------------------------------
#
# Keep the pristine store. If the user re-installs later we want the ORIGINAL
# originals, not a snapshot of a half-reverted state. Only drop the manifest.

if [[ ${#left[@]} -gt 0 ]]; then
    info "manifest keeps only the packages left installed: ${left[*]}"
    if [[ $DRY_RUN -eq 0 ]]; then
        tmp="$(mktemp)"
        jq --argjson left "$(printf '%s\n' "${left[@]}" | jq -R . | jq -s .)" '
            .packages = [.packages[] | select(.id as $id | $left | index($id))]
        ' "$MANIFEST" > "$tmp"
        mv "$tmp" "$MANIFEST"
    fi
else
    info "clearing manifest"
    run rm -f "$MANIFEST"
fi
echo "  kept pristine copies in $PRISTINE_DIR (delete by hand if you are sure)"

echo
ok "full uninstall complete. Open a new terminal window."
