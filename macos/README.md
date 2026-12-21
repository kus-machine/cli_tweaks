# macOS (zsh + Homebrew)

The Ubuntu setup, reproduced in zsh: the same prompt, macros, fzf keys,
banner and `keys` cheatsheet — see [docs/PARITY.md](../docs/PARITY.md) for
what matches and what is deliberately different on a Mac.

## 0. Homebrew

```
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

## 1. Try it first — nothing is installed or replaced

```
macos/try.sh
```

A zsh with this repo's `.zshrc`, read from a throwaway folder; `exit` leaves
it. Your `~/.zshrc` is not touched. Tools that are not installed yet (tldr,
WezTerm, a newer less) are simply skipped.

## 2. Install

```
macos/install.sh --all            # or pick: --packages --fonts --starship --configs --wezterm
```

- Your original `~/.zshrc`, `~/.tmux.conf` … are copied **once** into
  `~/.local/state/cli_tweaks/pristine/` before being replaced.
- Whatever Homebrew had installed already is recorded as pre-existing and is
  never removed by the uninstaller.
- **Lines of your own** (PATH additions, other tools' init lines) go in
  `~/.zshrc.local`. `~/.zshrc` is replaced as a whole on every `--configs`;
  `~/.zshrc.local` is read by it and never touched by cli_tweaks.
- `~/.zprofile` (Homebrew's `brew shellenv`) is not ours and stays as it is.

## 3. Go back

```
macos/uninstall.sh --configs      # your original dotfiles back; tools stay
macos/uninstall.sh --full         # ... and brew-uninstall what THIS installer added
macos/uninstall.sh --full --dry-run
```

Both are safe to repeat.

## Things that are different on a Mac

| | |
|---|---|
| **Alt** | the Option ⌥ key. In WezTerm the *left* Option is Alt; the right one types special characters only on keys cli_tweaks does not bind (not on letters, 1–9, `\`, `-`). In Terminal.app turn on Settings > Profiles > Keyboard > "Use Option as Meta key". |
| **Word jumps** | `Alt+← →` (Ubuntu/Windows: `Ctrl+← →` — macOS uses those for Mission Control). |
| **Panes** | WezTerm: `Cmd+Alt+arrows`, or `Ctrl+B` then an arrow. tmux: `Ctrl+B` then an arrow. Resize after `Ctrl+B`: `Alt+arrows` (not Ctrl). |
| **Mark text** | `Alt+Space` on the command line and in tmux's copy mode — `Ctrl+Space` switches the keyboard layout on a Mac. |
| **Copy / paste** | `Cmd+C` / `Cmd+V`. |
| **Icons show as `[?]`** | the terminal's font is not a Nerd Font. WezTerm uses FiraCode Nerd Font by itself; in Terminal.app pick one in Settings > Profiles > Font. |
| **F1, PgUp, Delete** | on a laptop keyboard: `Fn+F1`, `Fn+↑`, `Fn+Backspace`. |

## A key for "new terminal window" (by hand — not installed)

macOS has no built-in Ctrl+Alt+T. The Shortcuts app can do it (untested
steps, 2026-12-21):

1. Shortcuts > **+** > add the action **Run Shell Script** with
   `/opt/homebrew/bin/wezterm start`
2. Shortcut details (ⓘ) > **Add Keyboard Shortcut** > press `Ctrl+Option+T`.

Not `Ctrl+Shift+T`: many apps use it for "reopen closed tab".

## Files

| | |
|---|---|
| `.zshrc` | everything for the shell: aliases, keys, fzf, banner, `keys` |
| `keys.txt` | the cheatsheet text (`keys`, `Ctrl+B ?`) — update it with every key change |
| `.tmux.conf` | tmux: tabs on top, `pbcopy` clipboard, Ukrainian-layout twins |
| `try.sh` | the trial shell of step 1 |
| `install.sh`, `uninstall.sh`, `common.sh` | the installer, its revert, and their shared helpers (bash 3.2) |

`tests/macos-configs-roundtrip.sh` runs install → uninstall in a throwaway
`$HOME` and checks the originals come back byte for byte.
