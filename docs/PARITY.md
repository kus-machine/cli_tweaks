# Feature Parity Matrix

The **canonical experience** is defined by the Ubuntu 24 setup (`Ubuntu24/`).
Every other platform aims to reproduce it as closely as the OS allows.

Legend: ✅ done · 🟡 partial / drifted · 📝 planned · 🚫 not applicable

| Capability            | Tool / mechanism                    | Ubuntu24 | macOS (zsh) | Windows (pwsh7) |
|-----------------------|-------------------------------------|:--------:|:-----------:|:---------------:|
| Prompt                | **starship** (`shared/starship.toml`)| ✅       | ✅ (2026-12-21) | ✅ (newline fix 2026-10-12) |
| Terminal emulator     | **WezTerm** (`shared/wezterm.lua`); Alacritty parked in `legacy/alacritty/` 2026-10-18 | ✅ WezTerm | ✅ WezTerm (2026-12-21) | ✅ WezTerm |
| Open a terminal: `Ctrl+Alt+T` | Ubuntu: WezTerm becomes the default (`install-default-terminal.sh`); Windows: a PowerToys Keyboard Manager remap, set up by hand (`windows/README.md`) | ✅ (not in `keys` yet) | 🚫 (Spotlight / Dock) | 🟡 manual, PowerToys (a Start-menu shortcut key costs Explorer ~3 s) |
| Font                  | FiraCode Nerd Font                   | ✅       | ✅ (Terminal.app: set its font by hand) | ✅              |
| `ls` w/ icons         | **eza** — `l` `la` `lss`             | ✅       | ✅ (2026-12-21) | ✅              |
| `tree`                | eza `tree [depth]` + `tree1`..`tree9` | ✅       | ✅ (2026-12-21) | ✅ (seen 2026-10-18) |
| find                  | `fin` — fd from the current dir      | ✅       | ✅ (2026-12-21) | ✅              |
| Fuzzy search          | **fzf** + fd (Ctrl+T/R, Alt+C)       | ✅       | ✅ (2026-12-21) | ✅ PSFzf, lazy-loaded; both keyboard layouts (2026-10-18) |
| Command examples      | **tldr** (tealdeer) + `F1` while typing | ✅ | ✅ (2026-12-21) | ✅ (F1 seen 2026-10-18) |
| fzf previews          | bat file / eza tree / full command, `Ctrl+/` toggles | ✅ | ✅ (2026-12-21) | ✅ (cmd.exe syntax; seen 2026-10-18) |
| Inline autosuggestion | grey text as you type                | ✅ ble.sh| ✅ zsh-autosuggestions (grey 242) | ✅ PSReadLine |
| Input-line colours    | Tokyo Night faces (`Ubuntu24/configs/.blerc`) | ✅ | ✅ zsh-syntax-highlighting, Tokyo Night | 📝              |
| Smart cd              | **zoxide** (`z`, `zi`)               | ✅       | ✅ (2026-12-21) | ✅          |
| History (big, dedup, prefix ↑↓, shared live) | shell history opts        | ✅       | ✅ (2026-12-21) | ✅ (PSReadLine) |
| git shortcuts         | `gs` `gd` `gl`                       | ✅       | ✅ gs/gd/gl | ✅ (`gl` alias removed, checked 2026-10-12) |
| System monitor        | **btop** (`top`/`htop`)             | ✅       | ✅ (2026-12-21) | ✅ (btop4win)   |
| Multiplexer           | **tmux** (`t`/`ta`/`tk`/`tn`)       | ✅ (WezTerm: its own tabs/panes, tmux keys; tmux still there) | ✅ tmux; WezTerm tabs/panes (Cmd+Alt+arrows) | ✅ WezTerm tabs/panes, tmux keys (no detach) |
| Remote machines       | `sshp HOST` — ssh + a light profile for one session (`remote/`) | 🟡 checked in a container | 🟡 checked, not on a Pi | ❌ |
| Copy to clipboard     | tmux copy-pipe + `Alt+W` on the line | ✅ xclip | ✅ WezTerm: select = copy, Cmd+C/V; `Alt+W`; 🟡 tmux pbcopy not eyeballed | ✅ WezTerm: select = copy, Ctrl+C/V, Ctrl+B y (no Alt+W) |
| Word-jump keys        | Alt/Ctrl + arrows                    | ✅       | ✅ **Alt+← →** (not Ctrl: Mission Control) | ✅       |
| Word-delete keys      | Ctrl/Alt+Backspace ⌫word, Ctrl+Del word⌦ | ✅ ble.sh + readline fallback | ✅ Alt+Backspace, Alt+Delete | ✅ PSReadLine, pinned |
| Uninstall / revert    | manifest-driven uninstaller          | ✅ `--configs` ×3 + reinstall run for real 2026-10-18 (laptop); 🟡 `--full` dry-run only | 🟡 `macos/uninstall.sh`: round trip passes in a temp `$HOME`; not yet run for real | ✅ `-Cosmetic` ×2 + reinstall run for real 2026-10-18 |
| Startup banner + `keys` | cat + key macros on a new terminal; `keys` = full cheatsheet | ✅ | ✅ (`macos/keys.txt`, Ctrl+B ?) | ✅ (`windows/keys.txt`, Ctrl+B ?) |
| `less` keys on the UA layout | `shared/lesskey` (d = в, q = й …) | ✅ (2026-10-18) | 🟡 wired, less 710 installed; not eyeballed | ✅ |

**macOS, 2026-12-21 (first session on the Mac, macOS 15 / zsh 5.9):** the whole
feature set was ported into `macos/.zshrc` (+ `macos/keys.txt`) and checked in
`macos/try.sh` — a trial zsh that replaces nothing in `$HOME` — driven through
an isolated tmux: banner, starship, `l`/`tree`/`fin`/`z`, prefix ↑, word
jumps and deletes, Alt+W, F1, Ctrl+T / Ctrl+R / Alt+C with previews. The owner
tried it in Terminal.app the same day. "🟡 trial" in the table = works there,
**not installed yet**. `macos/install.sh` / `uninstall.sh` exist and pass
`tests/macos-configs-roundtrip.sh`; no real install has been run, WezTerm is
not installed (its macOS branch in `wezterm.lua` is unparsed), and the
input colours and the Ukrainian layout are not
eyeballed. Deliberate macOS differences: word jumps on `Alt+← →`, panes on
`Cmd+Alt+arrows` (WezTerm) / `Ctrl+B` + arrow (tmux), copy/paste on `Cmd+C/V`,
`alias ls=eza` kept. (Tab had no menu there until 2026-12-26; now the second Tab
opens one, as on Ubuntu -- zsh's own `menu select`.)

**macOS, later the same day:** installed for real — `install.sh --configs
--starship`, then `--packages --fonts --wezterm` (new: tealdeer, less 710,
FiraCode Nerd Font, wezterm@nightly; everything else was pre-existing).
WezTerm parsed `shared/wezterm.lua`, and the owner's first look in WezTerm
was "all fine", including Shift+Enter in Claude Code (native in WezTerm — no
binding of ours). Not walked through key by key: the Ukrainian layout, less
on it, tmux's pbcopy copy, Ctrl+B y. `uninstall.sh` has not been run for real.

Windows was installed and verified on 2026-07-12 (Windows 11, pwsh 7.6.3): all
tools install via winget, the profile loads clean, and every macro/tool resolves.
Interactive fzf keybindings and the live starship prompt need a real terminal to
eyeball, but their init runs without error.

**Windows, 2026-10-12 (branch `wezterm_dev`):** terminal switched to **WezTerm**,
which covers the tmux rows (tabs/panes with the same keys, Ctrl+B prefix plus
direct Alt keys) — the owner tested those live in a trial setup, together with
the banner, `keys`/Ctrl+B ?, Ctrl+B y, digit labels and the `less` keys on the
Ukrainian layout. The tools were then re-added (starship fix, fzf previews,
tldr + F1, alert) and checked programmatically only — rows marked "not
eyeballed". `install.ps1`/`uninstall.ps1` were rewritten and parse under 5.1
and 7, but have not been run end-to-end (docs/REMINDERS.md).

**Windows, 2026-10-18:** installed for real from the repo and eyeballed in
WezTerm by the owner: banner, starship, fzf keys + previews, F1, `tree`, `z`,
Ukrainian letters, Ctrl+D / Ctrl+R / Ctrl+T / Alt+C on both keyboard layouts
(fixed that day — see `__ct_twin_keys` in CLAUDE.md). `uninstall.ps1
-Cosmetic` twice (the 2nd run a no-op) and a reinstall left the manifest
consistent. (`alert`, the done-notification, was never eyeballed and was removed from all
three platforms on 2026-12-21 — the owner does not use it.)

**Ubuntu, 2026-10-18 (laptop, branch `wezterm_dev`):** the uninstaller rewrite
run for real. `./uninstall.sh --configs` three times: 5 originals restored
byte for byte from the pristine store, the 5 files that had none (`.blerc`,
bat themes, `wezterm.lua`, the Files extension) removed with their empty
dirs, Ctrl+Alt+T back to Alacritty, manifest + pristine store untouched; the
repeats changed nothing. One leftover fixed that day: Nautilus' `__pycache__`
for the extension. Then `./install.sh --configs --starship --wezterm` brought
back the same files (checksums) and the same manifest. `--full` was read as
`--dry-run` only (it would take WezTerm itself). WezTerm itself eyeballed by
the owner the same day; the branch was then merged into `main`.

SSH config is planned separately — see [PLAN.md](PLAN.md). Remote machines get
`sshp HOST` (🟡 prototype): the aliases, prompt and keys of this table in
plain bash, for that session only. Gaps: no grey suggestions and no highlighted
Tab menu (both are ble.sh; Tab / Shift+Tab walk the choices on the line
instead), no `Alt+W`, no Ukrainian `less` keys. No Windows version of `sshp`.

Inline autosuggestions landed on Ubuntu on 2026-07-28 via **ble.sh**
(`./install.sh --blesh`), which is the only way to get them in bash — readline
cannot draw ahead of the cursor. Verified live: suggestion in grey 242 (same
shade as the Windows profile's `InlinePrediction`), `Tab` completion, fzf
`Ctrl+T`/`Ctrl+R`/`Alt+C` and `UP` prefix search all still work. (The original
note here said startup was "unchanged, 0.27 s with and without" — that was
wrong. Measured 2026-10-05 on the laptop, time to first prompt: 0.14 s without
ble.sh, ~0.6 s with it — about 0.25 s to load ble.sh plus 0.17 s for
`ble-attach`, both inherent — and ~1.7 s once after every (re)install while
its caches rebuild; see the ble.sh startup notes in CLAUDE.md.) ble.sh's syntax highlighting is
kept but re-themed to Tokyo Night in `Ubuntu24/configs/.blerc`; its stock
palette was rejected. macOS gets the same suggestion feel from
`zsh-autosuggestions`, which `macos/.zshrc` already sources; its suggestion
colour is not pinned to 242 yet, and neither zsh nor pwsh colours the input
line at all yet (`zsh-syntax-highlighting` is installed on macOS but unthemed).

Ubuntu was re-verified on 2026-07-28 (Ubuntu 24.04, kernel 6.17 OEM) after two
real bugs were fixed: `.bashrc` sourced fzf's completion before bash-completion
(killing `Tab` in every non-login shell — i.e. everywhere except tmux), and the
installer had no uninstaller and destroyed the user's original dotfiles by
re-backing-up its own output on each run.

Review pass on 2026-10-05 (code read + checks on the Ubuntu laptop) fixed
several things that looked fine but were not:

- **`tr` is gone**, folded into `tree [depth] [path]` plus `tree1`..`tree9`
  shorthands (`tree3 /etc`), on all three shells. A bash function named `tr` shadowed
  coreutils `tr`: `echo foo | tr a-z A-Z` printed the helper's usage, and the
  bash-completion scripts for gcc, java, update-rc.d, invoke-rc.d,
  add-apt-repository and xdg-settings call `tr` internally, so their `Tab`
  silently broke.
- **Windows `gl` printed the current directory**: `gl` is PowerShell's built-in
  alias for `Get-Location`, and aliases beat functions. The profile now
  removes it first (not yet re-checked on Windows).
- **macOS UP/DOWN** used zsh's `history-search-backward`, which matches only the
  *first word* of the line; now `up/down-line-or-beginning-search` (whole
  prefix, cursor to end) — still untested on a Mac.
- **`fin`** on Ubuntu was `sudo find /` (password, crawls /proc and every
  mount); it now matches Windows: fd from the current directory. Both shells
  use the same fzf `--exclude` list.
- `l`/`la`/`lss` lost eza's `-h`, which is `--header`, not "human-readable".
- `tk` outside tmux now lists the sessions and asks before `kill-server`.
- Installers/uninstallers: re-runs no longer relabel what we installed as
  `preexisting` (Ubuntu), pre-existing fonts and pwsh modules are kept on
  uninstall, `uninstall.ps1 -Cosmetic` is safe to repeat, and `install.ps1`
  writes its manifest even when a component fails.

## Known drift / cleanup to reconcile

- **Terminal**: WezTerm on Windows, Ubuntu and macOS (PLAN decision 2). tmux stays on Ubuntu (ssh, detach). The WezTerm keys mirror tmux;
  WezTerm also has direct `Alt+\` `Alt+-` `Alt+Z` `Alt+X` / `Ctrl+Alt+arrows`
  pane keys that tmux does not have yet — add them there if they stick.
- **`keys` lives in three places**: Ubuntu's heredoc in `.bash_aliases`, Windows'
  `windows/keys.txt`, macOS' `macos/keys.txt`. Same format. Ubuntu's has an `@only tmux` and an
  `@only wezterm` block; the WezTerm one repeats Windows' tab/pane/copy rows —
  change both when a `wezterm.lua` key changes.
- **tmux.conf** is duplicated (`Ubuntu24/` and `macos/`) and 99% identical —
  candidate to move into `shared/tmux.conf`.
