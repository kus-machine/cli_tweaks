#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# remote/sshp without a network: a fake `ssh` stands in for the real one.
#   1. which command lines get the profile, and which stay plain ssh;
#   2. the packed command really starts a bash with the profile (the fake ssh
#      runs it here, in a throwaway $HOME). Needs bash 4+: skipped on a Mac.
# Real terminals (Tab, arrows, the prompt) are checked by hand.
# ---------------------------------------------------------------------------
set -euo pipefail

SSHP="$(cd "$(dirname "$0")/.." && pwd)/remote/sshp"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/cli_tweaks_sshp.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/bin" "$TMP/home"

cat > "$TMP/bin/ssh" <<'FAKE'
#!/bin/sh
for last; do :; done
case "$last" in "exec sh -c "*) packed=1 ;; *) packed= ;; esac
if [ "${FAKE_RUN-}" ]; then exec sh -c "$last"; fi
if [ "$packed" ]; then echo profile; else echo "plain: $*"; fi
FAKE
chmod +x "$TMP/bin/ssh"
export PATH="$TMP/bin:$PATH"

fail=0
check() {   # check <expected> <sshp arguments ...>
    local want="$1" got; shift
    got="$("$SSHP" "$@")"
    if [[ $got == "$want" ]]; then echo "ok    sshp $*"
    else echo "FAIL  sshp $*: got '$got', want '$want'"; fail=1; fi
}
check profile pi
check profile -p 22 pi
check profile -p22 -vA pi
check profile -vp 22 -J jump pi
check profile pi -p 22
check profile -- pi
check 'plain: pi uptime -s' pi uptime -s
check 'plain: -N -L 1:a:2 pi' -N -L 1:a:2 pi

if (( BASH_VERSINFO[0] >= 4 )); then
    out="$(printf '%s\n' 'type tree3 fin keys | grep -c "is a function"' 'keys | grep "^.*TYPING"' 'echo "host=$__ct_host"' 'exit 7' |
           HOME="$TMP/home" FAKE_RUN=1 "$SSHP" ssh://me@devkit:2222 2>/dev/null)" && rc=0 || rc=$?
    if [[ $rc == 7 && $out == *3* && $out == *TYPING* && $out == *host=devkit:2222* ]]; then echo "ok    the packed profile starts"
    else echo "FAIL  the packed profile: exit $rc, output: $out"; fail=1; fi
else
    echo "skip  the packed profile (bash $BASH_VERSION)"
fi
exit "$fail"
