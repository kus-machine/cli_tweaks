#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Round trip of the macOS dotfiles in a throwaway $HOME:
#
#   install --configs  x2   ->  our files deployed, originals captured ONCE
#   hand edit + install     ->  the edited file is saved before being replaced
#   uninstall --configs x2  ->  originals back byte for byte, ours gone,
#                               empty dirs pruned, the repeat changes nothing
#
# The macOS twin of tests/ubuntu-configs-roundtrip.sh; it guards golden rules
# 5 and 7 in CLAUDE.md. Run it before the first real install on a Mac, and
# after touching macos/common.sh, install.sh or uninstall.sh.
#
# Needs macOS (install.sh refuses anything else), bash 3.2+ and jq. No
# Homebrew call is made by --configs; nothing outside the temp dir is touched.
#
#   tests/macos-configs-roundtrip.sh
# ---------------------------------------------------------------------------
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

export HOME="$T/home"
unset XDG_STATE_HOME XDG_CONFIG_HOME XDG_CACHE_HOME BAT_CONFIG_DIR BAT_CACHE_PATH CLI_TWEAKS_TRY
mkdir -p "$HOME"

fails=0
pass() { printf '  \033[32mok\033[0m   %s\n' "$*"; }
fail() { printf '  \033[31mFAIL\033[0m %s\n' "$*"; fails=$((fails + 1)); }
same() {   # same <file> <file> <what>
    if cmp -s "$1" "$2"; then pass "$3"; else fail "$3 ($1 vs $2)"; fi
}
gone() {   # gone <path> <what>
    if [[ -e "$1" ]]; then fail "$2 ($1 still there)"; else pass "$2"; fi
}
snapshot() {   # every file under $HOME except the state dir and caches, with checksums
    (cd "$HOME" && find . \( -path ./.local/state -o -path ./.cache \) -prune -o -type f -print |
        LC_ALL=C sort | while IFS= read -r f; do shasum "$f"; done)
}
quiet() {      # run, show the output only when it fails
    local out
    if ! out="$("$@" 2>&1)"; then
        printf '%s\n' "$out"
        fail "command failed: $*"
        exit 1
    fi
}

# --- the "user's machine" before cli_tweaks --------------------------------
# .zshrc and .tmux.conf: plain originals. Nothing else exists (keys.txt,
# lesskey, the bat themes have no original).
printf '# my own zshrc\nexport PATH="$HOME/bin:$PATH"\n' > "$HOME/.zshrc"
printf 'set -g mouse on\n'                               > "$HOME/.tmux.conf"
cp "$HOME/.zshrc"     "$T/orig.zshrc"
cp "$HOME/.tmux.conf" "$T/orig.tmux.conf"

echo "== install --configs, twice"
quiet "$BASH" "$REPO/macos/install.sh" --configs
quiet "$BASH" "$REPO/macos/install.sh" --configs
M="$REPO/macos"
same "$HOME/.zshrc"                        "$M/.zshrc"             ".zshrc deployed"
same "$HOME/.tmux.conf"                    "$M/.tmux.conf"         ".tmux.conf deployed"
same "$HOME/.config/cli_tweaks/keys.txt"   "$M/keys.txt"           "keys.txt deployed"
same "$HOME/.config/cli_tweaks/lesskey"    "$REPO/shared/lesskey"  "lesskey deployed"
same "$HOME/.config/cli_tweaks/remote/sshp"         "$REPO/remote/sshp"         "sshp deployed"
same "$HOME/.config/cli_tweaks/remote/profile.bash" "$REPO/remote/profile.bash" "remote profile deployed"
same "$HOME/.config/bat/themes/tokyonight_night.tmTheme" \
     "$REPO/shared/bat/themes/tokyonight_night.tmTheme"            "bat theme deployed"
P="$HOME/.local/state/cli_tweaks/pristine"
same "$P/.zshrc"     "$T/orig.zshrc"     "pristine .zshrc is the user's, not ours (2nd run did not recapture)"
same "$P/.tmux.conf" "$T/orig.tmux.conf" "pristine .tmux.conf is the user's"
gone "$HOME/.local/state/cli_tweaks/edited" "no 'edited' copies after a plain re-install"
gone "$HOME/.zshrc.local"                   ".zshrc.local is not created for you"

echo "== a hand edit, then install --configs again"
printf '\n# my tweak\n' >> "$HOME/.zshrc"
cp "$HOME/.zshrc" "$T/edited.zshrc"
quiet "$BASH" "$REPO/macos/install.sh" --configs
same "$HOME/.zshrc" "$M/.zshrc" ".zshrc replaced by the repo's again"
saved="$(ls "$HOME/.local/state/cli_tweaks/edited"/.zshrc.* 2>/dev/null | head -n 1 || true)"
if [[ -n "$saved" ]]; then
    same "$saved" "$T/edited.zshrc" "the hand-edited .zshrc was saved first"
else
    fail "the hand-edited .zshrc was not saved"
fi
same "$P/.zshrc" "$T/orig.zshrc" "pristine .zshrc still the user's"

echo "== uninstall --configs (after another program appended to our .zshrc)"
printf '\n# Added by SomeTool\n' >> "$HOME/.zshrc"
cp "$HOME/.zshrc" "$T/appended.zshrc"
sleep 1    # the saved copies are named by the second
quiet "$BASH" "$REPO/macos/uninstall.sh" --configs
kept=0
for f in "$HOME/.local/state/cli_tweaks/edited"/.zshrc.*; do
    if cmp -s "$f" "$T/appended.zshrc"; then kept=1; fi
done
if [[ $kept -eq 1 ]]; then pass "the changed .zshrc was saved before the restore"; else fail "the changed .zshrc was lost"; fi
if [[ "$(jq '.files | length' "$HOME/.local/state/cli_tweaks/install-manifest.json")" == 0 ]]; then
    pass "reverted files dropped from the manifest"
else
    fail "manifest still lists reverted files"
fi
same "$HOME/.zshrc"     "$T/orig.zshrc"     ".zshrc restored"
same "$HOME/.tmux.conf" "$T/orig.tmux.conf" ".tmux.conf restored"
gone "$HOME/.config/cli_tweaks"    ".config/cli_tweaks pruned"
gone "$HOME/.config/bat"           ".config/bat pruned"
snapshot > "$T/after1"

echo "== uninstall --configs again, after the user edited the restored file"
cp "$T/orig.zshrc" "$T/first.zshrc"      # what the pristine store holds
printf '# weeks later\n' >> "$HOME/.zshrc"; cp "$HOME/.zshrc" "$T/orig.zshrc"
snapshot > "$T/after1"
quiet "$BASH" "$REPO/macos/uninstall.sh" --configs
snapshot > "$T/after2"
if cmp -s "$T/after1" "$T/after2"; then
    pass "second uninstall changed nothing"
else
    fail "second uninstall changed files:"; diff "$T/after1" "$T/after2" || true
fi
if [[ "$(wc -l < "$T/after1" | tr -d ' ')" == 2 ]]; then
    pass "only the two originals are left in \$HOME"
else
    fail "unexpected files left in \$HOME:"; cat "$T/after1"
fi

echo "== uninstall --full (no packages were recorded), then again"
quiet "$BASH" "$REPO/macos/uninstall.sh" --full --yes
gone "$HOME/.local/state/cli_tweaks/install-manifest.json" "manifest dropped by --full"
same "$P/.zshrc" "$T/first.zshrc" "pristine store kept"
quiet "$BASH" "$REPO/macos/uninstall.sh" --full --yes
same "$HOME/.zshrc" "$T/orig.zshrc" ".zshrc still the original"

echo "== install --configs after --full (the original changed meanwhile)"
n_edited="$(ls "$HOME/.local/state/cli_tweaks/edited" | wc -l | tr -d ' ')"
quiet "$BASH" "$REPO/macos/install.sh" --configs
same "$P/.zshrc" "$T/orig.zshrc" "pristine .zshrc is the newer original"
if ls "$P"/.zshrc.prev.* >/dev/null 2>&1; then pass "the older original kept as .prev"; else fail "older original not kept"; fi
if [[ "$(ls "$HOME/.local/state/cli_tweaks/edited" | wc -l | tr -d ' ')" == "$n_edited" ]]; then
    pass "a restored original is not mistaken for a hand edit"
else
    fail "re-install saved a bogus 'edited' copy"
fi

echo "== a symlinked dotfile is refused, a trial shell is refused"
quiet "$BASH" "$REPO/macos/uninstall.sh" --configs
printf 'x\n' > "$T/elsewhere.conf"; rm -f "$HOME/.tmux.conf"; ln -s "$T/elsewhere.conf" "$HOME/.tmux.conf"
if "$BASH" "$REPO/macos/install.sh" --configs >/dev/null 2>&1; then
    fail "install replaced a symlinked ~/.tmux.conf"
elif [[ -L "$HOME/.tmux.conf" ]]; then
    pass "symlinked ~/.tmux.conf left alone, install stopped"
else
    fail "symlink gone"
fi
rm -f "$HOME/.tmux.conf"; cp "$T/orig.tmux.conf" "$HOME/.tmux.conf"
if CLI_TWEAKS_TRY=1 "$BASH" "$REPO/macos/install.sh" --configs >/dev/null 2>&1; then
    fail "install ran inside a try.sh shell"
else
    pass "install refuses to run inside a try.sh shell"
fi
quiet "$BASH" "$REPO/macos/install.sh" --configs
quiet "$BASH" "$REPO/macos/uninstall.sh" --configs
same "$HOME/.zshrc" "$T/orig.zshrc" ".zshrc restored once more"

echo
if [[ $fails -eq 0 ]]; then
    echo "all checks passed"
else
    echo "$fails check(s) failed"
    exit 1
fi
