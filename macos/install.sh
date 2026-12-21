#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# cli_tweaks - macOS installer (Homebrew + zsh).
#
# The same component switches as Ubuntu24/install.sh and windows/install.ps1.
# Everything it does is recorded in a manifest, so ./uninstall.sh can put the
# machine back; whatever was installed already is flagged `preexisting` and is
# never removed. Your original dotfiles are captured once, on the first run.
#
# Try the shell config first, without installing anything:  ./try.sh
# ---------------------------------------------------------------------------
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$ROOT_DIR/.." && pwd)"
# shellcheck source=macos/common.sh
source "$ROOT_DIR/common.sh"

usage() {
cat <<EOF
macOS CLI Tweaks Installer

Usage:
  ./install.sh [options]

Options:
  --all          Everything below
  --packages     CLI tools from Homebrew: eza bat fd fzf ripgrep zoxide btop
                 tmux tealdeer (tldr), a current less, and the two zsh plugins
                 (autosuggestions, syntax highlighting)
  --fonts        FiraCode Nerd Font (the icons in l / tree need a Nerd Font)
  --starship     Starship prompt + shared/starship.toml
  --configs      ~/.zshrc, ~/.tmux.conf, the keys cheatsheet, less keys for the
                 Ukrainian layout, bat themes
  --wezterm      WezTerm (nightly) + shared/wezterm.lua: tabs and panes built
                 in, the same keys as on Ubuntu and Windows. Terminal.app is
                 left exactly as it is.
  --help         Show this help

Everything installed is recorded in
  $MANIFEST
so ./uninstall.sh can revert it. Your original dotfiles are captured once,
on the first install, into
  $PRISTINE_DIR

Lines of your own (PATH additions, other tools' init) belong in
~/.zshrc.local -- ~/.zshrc is replaced as a whole by --configs.

Examples:
  ./install.sh --all
  ./install.sh --configs

No default action exists.

EOF
}

[[ $# -eq 0 ]] && { usage; exit 1; }

do_packages=0 do_fonts=0 do_starship=0 do_configs=0 do_wezterm=0
while [[ $# -gt 0 ]]; do
    arg="$1"; shift
    case "$arg" in
        --all)       do_packages=1; do_fonts=1; do_starship=1; do_configs=1; do_wezterm=1 ;;
        --packages)  do_packages=1  ;;
        --fonts)     do_fonts=1     ;;
        --starship)  do_starship=1  ;;
        --configs)   do_configs=1   ;;
        --wezterm)   do_wezterm=1   ;;
        --help|-h)   usage; exit 0  ;;
        *)
            echo "Unknown option: $arg" >&2
            echo >&2
            usage >&2
            exit 1
            ;;
    esac
done

[[ "$(uname -s)" == Darwin ]] || die "this installer is for macOS (Ubuntu: Ubuntu24/install.sh)"

# --- components ------------------------------------------------------------

install_packages() {
    info "installing CLI packages (Homebrew)"
    # less: macOS 15 ships 581, one release too old to read shared/lesskey
    # (LESSKEYIN needs >= 582). Homebrew's comes first on PATH.
    # tealdeer is the `tldr` command (F1 on the command line uses it).
    # (jq is not listed: macOS 15 ships it, and where it is missing
    # common.sh has installed and recorded it already.)
    brew_install_tracked formula \
        eza bat fd fzf ripgrep zoxide btop tmux tealdeer less \
        zsh-autosuggestions zsh-syntax-highlighting
    # tldr's pages are a separate download; without them every lookup fails.
    if command -v tldr >/dev/null 2>&1 && ! tldr --list >/dev/null 2>&1; then
        info "downloading the tldr pages"
        tldr --update || warn "tldr --update failed (no network?) - run it later"
    fi
    echo
    ok "packages installed"
}

install_fonts() {
    local f
    info "installing FiraCode Nerd Font"
    # A FiraCode Nerd Font copied in by hand is yours: the cask would refuse
    # to install over it ("already a Font at ...") and stop the whole run.
    if ! brew_installed cask font-fira-code-nerd-font; then
        for f in "$HOME/Library/Fonts"/FiraCodeNerdFont*.ttf /Library/Fonts/FiraCodeNerdFont*.ttf; do
            if [[ -e "$f" ]]; then
                ok "FiraCode Nerd Font is already installed by hand ($f) - leaving it alone"
                return 0
            fi
        done
    fi
    brew_install_tracked cask font-fira-code-nerd-font
    echo
    ok "font installed"
    echo "   WezTerm uses it by itself. Terminal.app does not: pick a Nerd Font in"
    echo "   Settings > Profiles > Font, or the icons of l / tree show as [?]."
}

install_starship() {
    info "installing starship"
    brew_install_tracked formula starship
    # starship.toml is shared across Linux/macOS/Windows (see repo shared/)
    deploy_file "$REPO_ROOT/shared/starship.toml" "$HOME/.config/starship.toml"
    echo
    ok "starship installed"
}

install_configs() {
    local had_zshrc=0 theme
    info "installing zsh + tmux configuration"
    manifest_init
    # The first time only: a ~/.zshrc that is about to be captured may hold
    # lines of yours that the new one does not have.
    if [[ -f "$HOME/.zshrc" ]] && ! manifest_has files "$HOME/.zshrc"; then
        had_zshrc=1
    fi

    deploy_file "$ROOT_DIR/.zshrc"          "$HOME/.zshrc"
    deploy_file "$ROOT_DIR/.tmux.conf"      "$HOME/.tmux.conf"
    # the `keys` cheatsheet; .zshrc reads it from here
    deploy_file "$ROOT_DIR/keys.txt"        "$HOME/.config/cli_tweaks/keys.txt"
    # less's keys on the Ukrainian layout; .zshrc points $LESSKEYIN at it.
    deploy_file "$REPO_ROOT/shared/lesskey" "$HOME/.config/cli_tweaks/lesskey"
    # sshp: ssh that brings a light profile along for one session (remote/).
    deploy_file "$REPO_ROOT/remote/sshp"          "$HOME/.config/cli_tweaks/remote/sshp"
    deploy_file "$REPO_ROOT/remote/profile.bash"  "$HOME/.config/cli_tweaks/remote/profile.bash"

    # bat colour themes (shared/bat/themes, see the README there):
    # tokyonight_night is the default -- BAT_THEME in .zshrc -- and synthwave84
    # an alternative. bat picks new theme files up only after a cache rebuild.
    for theme in "$REPO_ROOT"/shared/bat/themes/*.tmTheme; do
        deploy_file "$theme" "$HOME/.config/bat/themes/$(basename "$theme")"
    done
    bat_refresh_theme_cache

    echo
    ok "zsh and tmux configuration installed"
    echo "   open a new terminal window (or run: exec zsh) to pick it up"
    if [[ $had_zshrc -eq 1 && ! -f "$HOME/.zshrc.local" ]]; then
        echo
        warn "your previous ~/.zshrc is kept in $PRISTINE_DIR/.zshrc"
        warn "  lines of your own that you still need (PATH additions, other tools'"
        warn "  init) go in ~/.zshrc.local - the new ~/.zshrc reads that file, and"
        warn "  cli_tweaks never touches it."
    fi
}

install_wezterm() {
    info "installing WezTerm (nightly)"
    # The stable release is from 2024-02; the config needs the nightly (as on
    # Windows and Ubuntu). A WezTerm.app that did not come from Homebrew is
    # yours: leave it, deploy only the config.
    if ! brew_installed cask wezterm@nightly && [[ -d /Applications/WezTerm.app ]]; then
        ok "a WezTerm.app is already in /Applications (not the wezterm@nightly cask) - leaving it alone"
    else
        brew_install_tracked cask wezterm@nightly
    fi
    deploy_file "$REPO_ROOT/shared/wezterm.lua" "$HOME/.config/wezterm/wezterm.lua"
    echo
    ok "WezTerm installed - start it from Launchpad / Spotlight"
    echo "   Its font is FiraCode Nerd Font (./install.sh --fonts)."
}

# Fixed order, each component at most once, regardless of flag order.
if [[ $do_packages -eq 1 ]]; then install_packages; fi
if [[ $do_fonts    -eq 1 ]]; then install_fonts;    fi
if [[ $do_starship -eq 1 ]]; then install_starship; fi
if [[ $do_configs  -eq 1 ]]; then install_configs;  fi
if [[ $do_wezterm  -eq 1 ]]; then install_wezterm;  fi

echo
info "done. manifest: $MANIFEST"
echo "   revert with: $ROOT_DIR/uninstall.sh --configs   (or --full)"
ssh_reminder "$REPO_ROOT/docs/SSH.md"
