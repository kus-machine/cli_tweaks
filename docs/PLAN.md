# Project Plan & Roadmap

**Goal:** one consistent, Ubuntu-24-style CLI experience across Linux, macOS,
Windows 11, and remote SSH targets (Raspberry Pi) — plus a clean, reworked set
of installers and a good SSH config.

_Last updated: 2026-12-21 (macOS pass started on the Mac)._

## Locked decisions

| # | Decision | Rationale |
|---|----------|-----------|
| 1 | **Windows = native PowerShell 7 only** (no WSL, no tmux) | Simpler; user wants a native Windows shell, not a Linux VM |
| 2 | **WezTerm on Windows and Ubuntu; macOS to decide in the Mac pass** (was: Alacritty everywhere; Windows changed 2026-10-12; Ubuntu's Alacritty option parked in `legacy/alacritty/` 2026-10-18 — two terminals meant every key change in three to four places; tmux stays for ssh/detach) | Windows has no tmux, and Alacritty alone has no tabs/panes — it "integrated badly". WezTerm has both built in, takes the tmux keys, and won a side-by-side trial against Windows Terminal and Rio. Ubuntu (2026-10-12): the owner wants to try both, so `install.sh` makes you name one (`--all --alacritty` / `--all --wezterm`), and the one you install becomes the default terminal (Ctrl+Alt+T, Files menu) — no separate flag, owner 2026-10-13; one `shared/wezterm.lua` serves Windows and Ubuntu; in WezTerm, tmux stays installed but is not started |
| 3 | **Remote/Pi = lightweight bash profile** (fuzzy + macros, no GUI/fonts) | Pi is headless; fast to push over SSH |
| 4 | **`shared/` holds portable configs** (starship, wezterm, ssh) | De-duplicate; platforms reference, never copy-in |
| 5 | **Adopt zoxide as canonical** and wire it everywhere | It was documented but never actually wired anywhere |

## Environment facts (this Windows machine, probed 2026-07-12)

> Since 2026-10-11 the box is back to a clean state (cli_tweaks removed by
> hand, see "Windows reset" below) except **PowerShell 7, which was kept**.

- Windows PowerShell **5.1** only; **pwsh7 not installed**.
- Package managers: **winget ✓**, **choco ✓**, scoop ✗ → standardise on winget.
- **git ✓** present; starship/fzf/eza/zoxide/fd/rg/bat/btop/alacritty all **missing**.
- pwsh7 profile target: `~/Documents/PowerShell/profile.ps1`.

## Status board

### ✅ Done (this pass)
- Full inventory of existing Ubuntu/macOS setup.
- Repo reorganised: added `shared/`, `docs/`, `windows/`.
- Moved `alacritty.toml` + `starship.toml` → `shared/`; updated Ubuntu scripts.
- Wrote docs: README, CLAUDE.md, ARCHITECTURE, PARITY, this plan.
- **Installed & verified the full Windows stack** on Windows 11 / pwsh 7.6.3
  (2026-07-12): winget installs pwsh7 + fzf/fd/eza/zoxide/rg/bat/btop4win +
  starship + alacritty + FiraCode Nerd Font; profile loads clean; every
  macro/tool resolves. Fixes landed from testing (see gotchas below).

### Windows gotchas learned while testing
- `install.ps1` **must be ASCII-only**: it runs under Windows PowerShell 5.1,
  which reads no-BOM `.ps1` as ANSI and turns em-dashes into phantom string
  delimiters → parse failure. Kept ASCII.
- **btop's command is `btop4win`** on Windows (no `btop` shim); profile falls back.
- **PSFzf must land in pwsh7's module dir** (`Documents\PowerShell\Modules`), not
  5.1's. Script now `Save-Module`s straight there.
- pwsh7 from winget installs as the **MSIX/Store build** (alias in
  `...\WindowsApps\pwsh.exe`), not an MSI in `Program Files`.
- Piping an inline multi-line `-Command` from 5.1 into `pwsh` mangles quotes —
  avoid; ask pwsh only for single quote-free expressions.
- Profile's `PredictionSource` needs a real terminal; now gated on
  `-not [Console]::IsOutputRedirected`.
- **Cursor lands on an extra line under the `▸`** (found 2026-10-11, fixed
  2026-10-12 on `wezterm_dev`): `shared/starship.toml`'s `format` ended with a
  real `\n` — the last line before the closing `"""` had no trailing `\`. bash
  builds PS1 with `$(...)`, which strips trailing newlines, so Ubuntu looked
  right; pwsh prints the prompt string as-is.

### Windows polish + uninstaller (done)
- *(Superseded 2026-10-12: Windows now uses WezTerm, the overlay is gone.)*
  **Alacritty launches pwsh 7**: `windows/alacritty-windows.toml` overlay
  (`[terminal.shell] program = "pwsh"`) appended to the shared config on deploy.
  Kept out of `shared/` because it would break Alacritty on Linux/macOS.
- **`-SetDefaultTerminal`** flag (in `-All`): sets Windows Terminal's default
  profile to the pwsh 7 profile; **`-SetWindowsDefaultTerminalApp`** (opt-in)
  sets the Windows system default-terminal-app to WT.
- **Install manifest** (`%LOCALAPPDATA%\cli_tweaks\install-manifest.json`)
  records packages (with a `preexisting` flag), deployed files + backups, the
  PSFzf module, fonts, and prior WT/terminal settings.
- **`windows/uninstall.ps1`** — `-Cosmetic` (configs/defaults only) and `-Full`
  (also removes tools/fonts/module we installed), `-WhatIf`, `-Yes` for pwsh7.
  Verified via dry run: it **skips packages flagged pre-existing**.
- Added `windows/README.md`.

### Ubuntu: inline autosuggestions (done, 2026-07-28)
- New component **`./install.sh --blesh`**: installs ble.sh (Bash Line Editor)
  from upstream's prebuilt nightly tarball into `~/.local/share/blesh`. No apt
  package exists; the last tagged release is from 2023 and predates the
  fzf/starship integrations.
- `.bashrc` loads it in two halves — `--attach=none` at the very top,
  `ble-attach` as the very last line — so bash-completion, fzf, starship and the
  `bind` lines register through ble.sh's emulation layer. starship ≥ 1.22 keys
  off `$BLE_VERSION` at init time and hooks itself in via `blehook`.
- fzf under ble.sh comes from `integration/fzf-{completion,key-bindings}`; the
  stock Debian scripts stay as the no-ble.sh fallback.
- Suggestion face pinned to `fg=242` to match Windows' `InlinePrediction`
  (ble.sh's default `fg=238,bg=254` is a light block, unreadable on Tokyo Night).
- ble.sh's default palette was rejected on sight (red builtins, blue keywords,
  hot-pink globs, white-on-red error blocks — "windows98"). Replaced with a
  **Tokyo Night palette** matching the terminal's (WezTerm's `Tokyo Night`), in a new
  `Ubuntu24/configs/.blerc` → `~/.blerc` (ble.sh's own init file, so all
  `bleopt`/`ble-face` lines moved out of `.bashrc`). Hue only: no bold, no
  underline, no background blocks; commands blue/cyan, own aliases+functions
  teal, keywords magenta, strings green, `$vars` yellow, operators light blue,
  comments+unset vars grey, errors red. Truecolor hex works in Alacritty and in
  tmux (`.tmux.conf` already sets `Tc`).
- **Editing-model fixes on top of stock ble.sh** (all in `.blerc`), after the
  defaults proved unusable in real use:
  - `UP`/`DOWN` → wrapper widgets that run `history-search-{backward,forward}
    hide-status:point=end:immediate-accept` **and then clear `_ble_edit_mark_active`**.
    Without the opts you get an interactive nsearch session with a
    `(nsearch#1: << !504 >>)` status line; without the mark reset the recalled
    line stays *selected*, and the next character typed replaces it.
  - **`Esc` = cancel, everywhere** (`auto_complete`, `menu_complete`, `nsearch`,
    `isearch`) — stock ble.sh binds only `Ctrl+G` and everything else beeps
    "unbound keyseq". Three separate things had to be true for it to work:
    `bleopt decode_isolated_esc=esc` (otherwise a lone `Esc` is held as the Meta
    prefix and never dispatched); binding every name the key arrives under —
    `ESC`, `C-[` and `C-M-[` (two Esc bytes composed as Meta, which is also what
    a shell still running the old config produces: ble.sh answers it with
    `unbound keyseq: C-M-[ C-M-[`, because `C-M-[ C-@` is a real stock binding
    and it waits for a second key); and doing it at the right moment per keymap
    (below). `Esc` is also bound to `nop` in the emacs keymap so that pressing
    it with nothing to cancel is silent rather than an error.
    `Ctrl+C` also leaves the Tab menu. Alt+<key> is unaffected — the terminal
    sends those as one burst.
  - Tab menu `__default__` → a local `menu_complete/cancel-default` widget, so
    typing narrows the list instead of appending to the highlighted candidate.
  - **Binding timing per keymap** (each keymap is built lazily and its `define`
    drops anything bound earlier, so a bind straight from `.blerc` is silently
    ignored): `nsearch`/`isearch` bind inside
    `blehook/eval-after-load keymap_emacs`; `auto_complete`/`menu_complete` are
    already built by the time the `complete` load hook runs, so their bindings
    hang off `ble/function#advice after ble-decode/keymap:<name>/define`.
- Manifest/uninstall: `record_dir` grew a `preexisting` flag, and
  `uninstall.sh --full` now removes directory trees flagged as ours
  (`~/.local/share/blesh`, `~/.cache/blesh`). A ble.sh the user installed
  themselves is detected and left alone.

### Clipboard / copying (done, 2026-07-29)
- **tmux copies go through `xclip`**, not tmux's default OSC 52
  (`set-clipboard external`) — Alacritty accepts that only under some `TERM`
  values, which is why mouse copies reached the clipboard unpredictably.
  `copy-pipe-and-cancel 'xclip -selection clipboard -in'` on
  `MouseDragEnd1Pane`, `Enter`, `y`, plus rebound double/triple-click (tmux's
  own bindings route those through OSC 52 too). Every binding is duplicated
  into `copy-mode` **and** `copy-mode-vi`: tmux only uses the -vi table when
  `mode-keys` is vi, and ours is emacs. `xclip` added to `--packages`.
- **Alacritty `selection.save_to_clipboard = true`** so a mouse selection
  needs no `Ctrl+Shift+C` (Alacritty is in `legacy/alacritty/` since 2026-10-18).
- **`Alt+W` copies the command line** (`blerc/copy-to-clipboard`): selection if
  there is one, whole line otherwise, into both the system clipboard and
  ble.sh's kill-ring. ble.sh's stock copy only fills the kill-ring, so a
  `Shift`+arrow selection could be deleted but not pasted out. Use
  `ble/util/put`, not `ble/util/print`: a trailing newline would submit the
  line when pasted. Clipboard tool is picked at startup (wl-copy on Wayland →
  xclip → xsel → pbcopy) so the file stays portable.
- **`Shift+PageUp/PageDown`** page through tmux history, and
  **`escape-time 10`** (was tmux's 500 ms default) stops tmux delaying every Esc
  — which directly affects the ble.sh Esc bindings above.
- Not fixable, documented instead: under tmux, `Shift`+drag +`Ctrl+Shift+C`
  cannot scroll. That selection is Alacritty's, and Alacritty's scrollback is
  empty while tmux runs — the history is tmux's, so the copy must be tmux's.
- macOS `.tmux.conf` got the same bindings with `pbcopy` — **untested**, no Mac.

### Review fixes (done, 2026-10-05)
Full repo review; fixed on the Ubuntu laptop (`apavlyuk-IdeaPad-Slim-5-14IRH10`),
where the bash side was exercised for real. The Windows and macOS edits are
**unvalidated** (no pwsh/zsh there).
- **`tr` removed** (bash + pwsh + zsh): the bash function shadowed coreutils
  `tr`, breaking pipes and the bash-completion of gcc/java/update-rc.d/... .
  Its job moved into `tree [depth] [path]` plus `tree1`..`tree9` shorthands
  (`tree3 /etc`); macOS's classic-`tree` alias and `tr1`..`tr4` went too.
- **Manifest: first record wins.** A re-run of `--packages`/`--starship`
  re-recorded what we installed last time as `preexisting: true` (verified by
  simulation), so `uninstall.sh --full` would never remove it.
  `apt_install_tracked`/`record_bin`/`record_font` now keep an existing entry.
- **Legacy backups:** on a machine the pre-manifest installer touched,
  `deploy_file` captures the oldest `<file>.bak*` as the pristine original
  instead of the old cli_tweaks deploy sitting in `$HOME`.
- **Fonts** already present before install are flagged `preexisting` and kept
  on uninstall (Ubuntu + Windows).
- `.bashrc`: starship, fzf-under-ble.sh and the fd-based `FZF_*` commands are
  now guarded; new `~/.bashrc.local` hook before `ble-attach`.
- `fin` = fd from the current dir (was `sudo find /`); `l`/`la`/`lss` drop
  eza's `-h` (= `--header`); `tk` asks before killing the whole tmux server.
- tmux declares `RGB` via `terminal-features` for `xterm-256color` and
  `alacritty`; Alacritty no longer requests a FiraCode italic that does not
  exist; `.gitattributes` pins `.blerc` to LF.
- **Windows** (untested): `gl` alias for Get-Location removed so `gl` is
  `git log`; Alt+C bound to PSFzf's fuzzy cd; fzf excludes match Ubuntu;
  `install.ps1` records before acting, saves the manifest in `finally`,
  backs up each config only once, flags pre-existing modules/fonts, and no
  longer corrupts WT `settings.json` via `[regex]::Replace(..., 1)`;
  `uninstall.ps1` drops reverted entries (safe to repeat), never deletes a
  file whose backup is missing, keeps pre-existing modules/fonts, exits 1
  without a manifest.
- **macOS** (untested): UP/DOWN use `up/down-line-or-beginning-search` (zsh's
  `history-search-backward` only matched the first word); plugins are looked
  up in both Homebrew prefixes and syntax-highlighting is sourced last.

### Startup banner + `keys` (done on Ubuntu, 2026-10-05)
- New terminal → ASCII cat (by hjw; the owner's name in the box, credit in a
  comment) beside the most-forgettable macros; `keys` prints the full
  cheatsheet (commands, command-line keys, tmux, terminal) through
  `less -FRX`. Keys are spelled as on the keyboard (`Ctrl+T`, `Alt+C`, `↑`),
  no `^T` / `M-c` shorthand.
- Shown once per terminal: first pane of a new tmux session only, top-level
  shells only (`SHLVL` 1); 79+ columns for the cat, one line from 40, nothing
  below; `CLI_TWEAKS_BANNER=0` in `~/.bashrc.local` turns it off.
- Canon gaps closed first so the banner does not advertise missing things:
  `gd`/`gl` aliases and **zoxide** (`--packages` + `zoxide init bash`) on Ubuntu.

### ble.sh startup (done, 2026-10-05)
- Symptom: new terminals opened slowly, sometimes with lines flashing by or
  left behind (`ble/term.sh: updating tput cache for TERM=xterm-256color...`).
- Causes found by profiling each `.bashrc` block in a tmux pane: 64 separate
  `ble-face` calls (~110 ms) → one array-based call; the default
  char-width auto-probe printed `[▽] [▶] …` and queried the cursor on every
  start → pinned `west` / `15.1` (what the probe detects for tmux 3.4 and
  Alacritty 0.13.2); `install-blesh.sh` reinstalled ble.sh on every run,
  invalidating all its caches → now skips an intact ble.sh (update with
  `ble-update`). ~0.78 s → ~0.6 s to prompt; the rest is ble.sh itself.

_SSH config and the Raspberry Pi / remote profile are intentionally **plan-only**
for now (below) — nothing implemented yet._

### 🧪 To try: zsh instead of bash + ble.sh on Linux (user's call, later)
ble.sh in daily use (2026-10-05): input lag (it is a line editor written in
bash), `git checkout -⇥` breaks (the space before `-` vanishes, candidates
do not fit — a clash with git's bash-completion script), no descriptions for
subcommands or git sub-options (option descriptions from man pages DO work:
`grep --co⇥`), and leftover default colours ("acid blue"). Candidate fix:
**zsh** + `zsh-autosuggestions` + `zsh-syntax-highlighting` (both apt) +
**fzf-tab** (git clone): zsh's own completion system has descriptions for
git / systemctl / apt …, it is C-fast, and macOS already runs zsh — so one
shared zshrc could serve Linux and macOS.
- Trial first, without touching bash: `apt install zsh zsh-autosuggestions
  zsh-syntax-highlighting`, a trial config in its own `ZDOTDIR`, start `zsh`
  in one window, `exit` to leave.
- If adopted: shared zshrc (Linux + macOS), port banner / `keys` / aliases /
  fzf previews, tmux `default-shell`, `chsh`, manifest + uninstall; ble.sh
  becomes optional.
- Alternatives considered: plain bash without ble.sh (fastest, but no grey
  suggestions), fish (best out of the box, different syntax), nushell (new
  language).

### 🗄️ Shelved: one identical shell on Windows too
Decided 2026-10-05: too complex for now — Windows stays native pwsh. Options
on record: zsh on Linux/macOS + pwsh on Windows with **carapace** for the same
Tab descriptions in both; **WSL2** (literally the same zshrc; reverses locked
decision 1); **WezTerm** on all three for identical tabs/panes without tmux
(now adopted on Windows — see below; Linux/macOS still open);
nushell / pwsh everywhere (rejected: new language / foreign on Unix).

### Windows reset + WezTerm (2026-10-11/12, branch `wezterm_dev`)
- **Why:** the first Windows setup took ~5 s to open, printed errors, Alacritty
  "integrated badly" (no tabs/panes without tmux), and starship put the cursor
  on a line below the prompt.
- **Reset by hand, not with `uninstall.ps1`:** its manifest had flagged every
  package `preexisting` (the first installs ran without a manifest) and its
  "backups" were older copies of our own configs. Everything was moved to a
  logged quarantine folder, tools winget-uninstalled (starship/Alacritty MSIs
  needed elevation), dead PATH entries removed; PowerShell 7 kept.
- **Terminal trial**, all portable and side by side, no repo edits: WezTerm
  nightly vs Windows Terminal 1.25 (portable) vs Rio 0.5.28. Rio mostly did not
  work; **WezTerm chosen** for built-in tabs/panes, a Lua config and the tmux
  keys (Ctrl+B leader + direct Alt keys).
- Owner-driven decisions: **no Ctrl+Shift bindings** (it is the layout
  switch); **physical keys** so Ctrl/Alt bindings work on the Ukrainian layout;
  labels in overlays are **digits** (same on both layouts); Ctrl+B timeout
  5 s; hints worded like Ubuntu's tmux hint line; normal Windows title bar
  (integrated buttons rendered wrong with the Nerd Font); every feature
  documented → `windows/keys.txt` (`keys`, Ctrl+B ?) + the Ubuntu **banner
  ported** to pwsh (new windows/tabs, not splits).
- **Startup ~5 s → ~0.4 s** (pwsh ~0.2 s + profile ~0.2 s): no posh-git,
  PSFzf lazy-loaded on first Ctrl+T/R/Alt+C (~0.5 s saved), `starship init` /
  `zoxide init` cached as scripts (starship's `prompt --continuation` spawn
  baked in as text), starship trailing-newline fix in `shared/starship.toml`.
  `CLI_TWEAKS_TIMING=1` prints a per-block table.
- New: tealdeer (`tldr`) + **F1** like Ubuntu; fzf previews (bat/eza, via
  cmd.exe syntax); `alert` → Windows toast via OSC 777; `Ctrl+D` exits;
  `Ctrl+B y` copies the last command's output (OSC 133;C on Enter);
  `shared/lesskey` gives `less` its keys on the Ukrainian layout.
- Installer/uninstaller rewritten around what the reset taught (record before
  acting, check winget results, elevated retry for MSIs, dead-PATH cleanup,
  PSGallery left untrusted, data dirs + caches tracked). **Not yet run
  end-to-end** — that is step 0 below / docs/REMINDERS.md.

### 📝 Next up (priority order)
0. ✅ **Branch `wezterm_dev` merged into `main`** (2026-10-18), validated on
   Windows and on the Ubuntu laptop. Its Windows leftovers are done
   (2026-12-31): pwsh-startup re-measured (~0.22 s, within budget), the three
   installer-polish items closed, and the old quarantine folder removed.
1. **Ubuntu installer safety fixes** — the uninstaller half was done
   2026-10-12 (apt simulation, record-before-act, repeat-safe); the install
   half is still in docs/REMINDERS.md.
1a. ✅ WezTerm tried on Ubuntu (2026-10-18) — it stays the only terminal;
   Alacritty parked in `legacy/alacritty/` (decision 2). `shared/lesskey`
   wired on Ubuntu the same day.
2. ✅ **CI on GitHub Actions** (2026-10-18): shellcheck, `.ps1` parse under
   5.1 + 7 with the ASCII rule, TOML/Lua/lesskey syntax, and the Ubuntu
   install/uninstall round trip — `.github/workflows/check.yml`.
3. **macOS rewrite to parity** — IN PROGRESS since 2026-12-21, on the Mac.
   Done: terminal picked (WezTerm); every feature ported to `macos/.zshrc` +
   `macos/keys.txt` and tried in `macos/try.sh`; `macos/install.sh` /
   `uninstall.sh` / `common.sh` + `tests/macos-configs-roundtrip.sh` + a CI job.
   Installed for real the same day (configs, starship, packages, font,
   WezTerm); the owner's first look was fine. Left: see docs/REMINDERS.md
   section 2 (a key-by-key pass, a real uninstall + reinstall, the terminal
   hotkey).
   The original notes for this step:
   (needs a Mac to test). Owner, 2026-10-18:
   not yet — first settle and try everything on Ubuntu/Windows, then do the
   Mac in one go. The zsh banner + `keys` belong to that pass.
   - **Pick the terminal first**: WezTerm (`shared/wezterm.lua` already runs
     on two OSes) is the obvious one now that Alacritty is legacy. On macOS
     it needs `send_composed_key_when_left_alt_is_pressed = false` (or the
     right-Alt variant), else every `Alt+…` key types a special character.
   - Add starship + `shared/starship.toml`.
   - eza `l`/`la`/`lss`, `fin`; fzf + fd backend; zoxide; btop.
     (`tree`/`tree1`..`tree9` already landed in `.zshrc`, untested.)
   - Pin `ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE=fg=242` so the grey suggestion matches
     Ubuntu's ble.sh and Windows' PSReadLine.
   - Reconcile git aliases to `gs`/`gd`/`gl`.
   - (If Alacritty after all: `[window] option_as_alt = "Both"`, same reason.)
   - Add `macos/install.sh` (brew-based, same component model).
4. **SSH config (design + manual how-to doc; NOT auto-installed).** Started
   2026-12-21: `docs/SSH.md` covers the hang on a dead host (ServerAlive*,
   the `Enter ~ .` escape, ConnectTimeout) and the Ubuntu / macOS installers
   print a reminder; the rest below is still to talk through. Wanted,
   but talk it through with the owner in detail first (what exactly, how)
   before writing anything. Cover:
   autoconnect (ControlMaster multiplexing), auto-disconnect on dead links
   (ServerAlive*), agent forwarding scoped to trusted hosts, and "connect by
   last octet" subnet macros. Ship a doc explaining how to apply it and edit the
   macros by hand — do not wire it into any installer.
5. **Raspberry Pi / remote profile.** Designed 2026-12-22: one light
   profile (`remote/profile.bash`), two ways to deliver it. (a) For one
   session, nothing left behind: `sshp HOST` (deployed by `--configs` on Ubuntu + macOS) -- prototype,
   tested against a Debian 12 container over real ssh, NOT yet on a Pi.
   (b) To keep, for the devkits: `sshp --install HOST` / `--uninstall`, with
   apt packages behind a separate flag -- not started; try (a) first.
   Rejected: `RemoteCommand` in `~/.ssh/config` (clashes with
   `ssh HOST CMD`). Original wish:
   Lightweight bash (fuzzy + macros, optional
   starship), no GUI/fonts; a way to push it over SSH. Validate on real hardware.
6. **Consider `shared/tmux.conf`** (merge the two near-identical copies).

### 💡 Backlog / nice-to-have
- **One list instead of copies** (proposed 2026-10-18, later): the fzf
  `--exclude` list lives in both `.bashrc` and the pwsh profile — move it to
  a file in `shared/`; the key descriptions live in three places (Ubuntu
  `keys` heredoc, `windows/keys.txt`, `HINTS` in `wezterm.lua`) — a small
  script that checks they agree.
- **pwsh startup** re-measured 2026-12-31: profile ~0.22 s (starship ~0.115 s
  of it), essentially at the ~0.2 s budget; the slow COLD WezTerm start is
  Windows Defender, not the profile (owner declined an exclusion, CLAUDE.md).
- `bat` theme aligned with Tokyo Night (matches alacritty). Done 2026-10-05:
  `shared/bat/themes/tokyonight_night.tmTheme` (default) + `synthwave84`,
  deployed by `--configs`; `ansi` was rejected as too few colours.
- ~~Tokyo Night colours for fzf / eza~~ — tried 2026-10-05 (selection #283457,
  grey metadata): user found it too dark, prefers the defaults. Don't re-propose.
  btop's built-in `tokyo-night` theme is left to the user's own btop menu.
- Windows Terminal profile as an alternative GUI (decision was Alacritty, but
  WT integrates well — optional).
- A top-level cross-platform `bootstrap` doc / one-liner per OS.
- Neovim config if the user adopts an editor beyond nano.
- ~~CI check that `shared/` files stay valid TOML~~ — done 2026-10-18 (check.yml).
- **starship.toml unused blocks — keep, decided 2026-10-11.** `[time]`,
  `[cmd_duration]` and `[status]` are configured but not in the custom
  `format` (and `[git_branch].symbol` is set but `$symbol` is not in its
  format), so none of them renders. That is deliberate: the owner switched
  them off by hand and keeps them as ready-made blocks to re-enable. Don't
  flag or delete them.

## Per-want traceability (original request)

1. **macOS + Windows close to Ubuntu** → PARITY.md matrix; Windows drafted,
   macOS planned (step 3).
2. **Rework install scripts** → componentised model kept; `shared/` removes
   duplication; Windows installer added; macOS installer planned.
3. **SSH config** → planned (step 4). Manual how-to doc, **not** auto-installed:
   autoconnect (ControlMaster), auto-disconnect (ServerAlive*), scoped agent
   forwarding, last-octet subnet macro.
4. **rpi SSH experience** → planned (step 5): lightweight bash profile
   (fuzzy + macros), no GUI/fonts.
