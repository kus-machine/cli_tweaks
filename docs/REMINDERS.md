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

## 2. After the macOS pass (2026-12-21)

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
   of `install.sh`) is untested there. `windows/install.ps1` now prints one too
   (`Show-SshReminder`, added 2026-12-31; parses under 5.1 + 7, and `ssh -G` on
   this box reports `ServerAliveInterval 0` so it would fire) — but it has not
   yet run inside a real end-to-end `install.ps1`. And apply docs/SSH.md by
   hand on the Windows box (the Ubuntu machines reportedly have it already).
