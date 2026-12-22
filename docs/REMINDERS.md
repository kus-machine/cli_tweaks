# Open reminders

Things the owner asked to be reminded about. **Claude: at the start of a
session, if this file has open items, mention them to the user in a line or
two before anything else** (see CLAUDE.md). Do not start fixing them unasked.
When an item is done, delete it (git history keeps the record); when the file
has no open items left, leave just this header.

---

## 1. Ubuntu installer safety fixes (install side)

_Added 2026-10-11 (review on the Windows box). The **uninstall** half was fixed
and sandbox-tested on SF-WS1181 on 2026-10-12 (apt simulation instead of
`autoremove`, record-before-act in deploy_file / ble.sh / tldr, jq recorded,
repeat-safe, empty dirs pruned, pristine copy reused after `--full`). Left:_

1. **Any old `<file>.bak` is assumed to be the user's original.**
   `scripts/common.sh`, `oldest_backup_of` (used by `deploy_file`): a
   `~/.bashrc.bak` the user made by hand years ago becomes "the original".
   Careful: on the laptop `~/.bashrc.bak` / `~/.bash_aliases.bak` ARE the
   originals, so plain `.bak` cannot simply be dropped — ask, or show the
   candidate and its date.

2. **Re-running `--configs` silently overwrites edits.**
   `deploy_file`: once a path is in the manifest, the next install writes
   straight over it. Hand edits to `.tmux.conf`, `.blerc`, `starship.toml`,
   `wezterm.lua` are lost (only `.bashrc` has an escape
   hatch: `.bashrc.local`).
   Fix idea: if the current file differs from both the repo source and the
   pristine copy, save a `.bak.<ts>` first and say so.

3. **`install-starship.sh` pipes curl into sh without `-f`.**
   `curl -sS https://starship.rs/install.sh | sh` — an HTTP error page or a
   truncated download is executed as a script. `--starship` alone also never
   ensures curl is installed, and `/usr/local/bin/starship` is hard-coded.
   Fix idea: `curl -fsSL` into a temp file, check the exit code, then run it;
   `apt_install_tracked curl` first; detect the binary path after install.

4. **SF-WS1181's own manifest** says `~/.bash_aliases` and `~/.tmux.conf` had
   no original (`pristine: null`), so `uninstall.sh --configs` there DELETES
   them. The real old `.tmux.conf` is probably
   `~/.tmux.conf.bak.20260608_154748` (owned by root, 756 bytes). Decide, then
   copy it into the pristine store and fix the manifest entry by hand.

5. **`install-wezterm.sh` never repairs a missing apt source.**
   _Added 2026-10-18._ With `wezterm-nightly` installed it skips the
   repository step, so a `wezterm.list` disabled by a release upgrade (see
   CLAUDE.md) stays off. Fix idea: if the manifest records the source as ours
   and it is missing, put it back (and drop a `wezterm.list.distUpgrade`).

---

## 2. Windows leftovers after the `wezterm_dev` merge

_`wezterm_dev` was validated on Windows and Ubuntu and merged into `main` on
2026-10-18 (git history has the full record). Do these **on the Windows box**._

1. **pwsh startup, slightly over budget (low priority).** Measured after a
   fresh boot, 2026-10-18 (`CLI_TWEAKS_TIMING` now shows the whole chain):
   pwsh -> profile 0.33 s, profile 0.22 s (env+PATH 59 ms, zoxide 36,
   PSReadLine 29, banner 28, layout twins 27, starship 23), first prompt
   0.07 s — ~0.3 s in a git repo. The slow COLD WezTerm start is Windows
   Defender, not this (CLAUDE.md); the owner declined an exclusion.
2. **Small installer leftovers:** `uninstall.ps1 -Cosmetic` removes the
   WezTerm Start-menu shortcut (an install artifact); every
   `-SetDefaultTerminal` run piles up another `settings.json.bak.<ts>`;
   `-Starship` prints "already present - will not be removed" although the
   manifest correctly keeps it as ours.
3. Delete `C:\Users\pawla\cli_tweaks_cleanup_20261011_224657\` (quarantine
   of the old install; `cleanup.log` maps every file) — nothing in it is
   needed now that the new install works.

---

## 3. After the macOS pass (2026-12-21)

_macOS was installed for real on 2026-12-21 and looked fine at first glance.
Left over:_

1. **On the Mac, not walked through yet:** Ctrl+R / Alt+C and `less` (q, d)
   on the Ukrainian layout; `Ctrl+B y`; tmux's pbcopy copy; whether `ґ` sits
   where `macos/.tmux.conf`'s Ukrainian twins expect it on the Ukrainian-PC
   layout; Shift+Enter in Claude Code INSIDE tmux (four `extended-keys` lines
   were added to `macos/.tmux.conf`, untested).
2. **`macos/uninstall.sh --configs` + reinstall for real** (only the
   throwaway-`$HOME` round trip has run), then flip that PARITY row to ✅.
3. **A key that opens a new WezTerm window on macOS** (Ubuntu's Ctrl+Alt+T):
   by hand, Shortcuts.app — the steps in `macos/README.md` are untested.
4. **Edited blind from the Mac, verify there:**
   - _Ubuntu:_ `alert` was removed from `.bash_aliases` (owner: not needed);
     `Ctrl+B` + arrow now moves between WezTerm panes; Shift+Enter in Claude
     Code should work in WezTerm as it does on the Mac (WezTerm's own doing) —
     if it does not, note it in CLAUDE.md. `Ubuntu24/configs/.tmux.conf` did
     NOT get the `extended-keys` lines.
   - _Windows (configs deployed 2026-12-23):_ press `Ctrl+B` + arrow between
     two panes, and Shift+Enter in Claude Code and at the pwsh prompt (now
     sent as Ctrl+Enter, see CLAUDE.md).
5. **SSH reminder, the other machines.** `docs/SSH.md` + `ssh_reminder` were
   added on the Mac. Ubuntu's copy (in `scripts/common.sh`, called at the end
   of `install.sh`) is untested there; `windows/install.ps1` has no reminder
   yet. And apply docs/SSH.md by hand on the Windows box (the Ubuntu machines
   reportedly have it already).
