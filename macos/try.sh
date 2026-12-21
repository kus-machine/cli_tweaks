#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# cli_tweaks - try the macOS zsh setup WITHOUT installing it.
#
#   macos/try.sh            a zsh with the repo's .zshrc; `exit` to leave
#   macos/try.sh -c 'cmd'   run one command in it (used by the checks)
#
# Nothing in $HOME is replaced: zsh reads its config from a throwaway folder
# ($ZDOTDIR), and so do starship, bat and `keys` ($XDG_CONFIG_HOME). The folder
# holds links to the files in this repo, so an edit shows up in the next
# `try.sh` -- and it is deleted when you leave.
#
# What it does share with your real setup: the command history
# (~/.zsh_history -- the commands you type here are added to it, like in any
# other window), zoxide's folder database, and whatever is installed.
# Your ~/.zshrc.local, if you have one, is read too.
#
# XDG_CONFIG_HOME points at the throwaway folder for EVERYTHING started from
# this shell: a program that saves its settings there (gh, btop, nvim ...)
# loses them on exit. And install.sh / uninstall.sh refuse to run in here.
#
# It installs nothing: a tool that is missing (tldr, WezTerm, a newer less)
# is simply skipped, exactly as it would be after a partial install.
# ---------------------------------------------------------------------------
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"

TRY="$(mktemp -d "${TMPDIR:-/tmp}/cli_tweaks_try.XXXXXX")"
trap 'rm -rf "$TRY"' EXIT

mkdir -p "$TRY/zdotdir" "$TRY/config/cli_tweaks" "$TRY/config/bat/themes" "$TRY/cache"
ln -s "$HERE/.zshrc"             "$TRY/zdotdir/.zshrc"
ln -s "$HERE/keys.txt"           "$TRY/config/cli_tweaks/keys.txt"
ln -s "$REPO/shared/lesskey"     "$TRY/config/cli_tweaks/lesskey"
ln -s "$REPO/remote"             "$TRY/config/cli_tweaks/remote"
for theme in "$REPO"/shared/bat/themes/*.tmTheme; do
    ln -s "$theme" "$TRY/config/bat/themes/$(basename "$theme")"
done

export CLI_TWEAKS_TRY=1
export ZDOTDIR="$TRY/zdotdir"
export XDG_CONFIG_HOME="$TRY/config"
export STARSHIP_CONFIG="$REPO/shared/starship.toml"
# bat sees new themes only after a cache rebuild; keep that cache in the
# throwaway folder too, away from ~/.cache/bat.
export BAT_CACHE_PATH="$TRY/cache/bat"
if command -v bat >/dev/null 2>&1; then
    bat cache --build >/dev/null 2>&1 || true
fi

if [[ $# -eq 0 ]]; then
    printf '\033[36m==>\033[0m trial zsh from %s  (exit to leave; ~/.zshrc untouched)\n' "$HERE/.zshrc"
fi
# SHLVL=0: this zsh counts as a top-level shell, so the banner shows as it
# would in a new terminal window. Not `exec`: the trap must run afterwards.
SHLVL=0 zsh -i "$@"
