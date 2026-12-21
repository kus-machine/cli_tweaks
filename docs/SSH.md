# SSH client settings — a manual step

**Not installed by cli_tweaks, on purpose.** `~/.ssh/config` holds host
names, user names and key paths — private, different on every machine, and
not something a public repo should carry or an installer should patch. So
this is a checklist to apply **by hand** on each new machine. The installers
only print a reminder (and only while the setting below is missing).

Where the file is:

| OS | file |
|---|---|
| Linux, macOS | `~/.ssh/config` (create it if missing; `chmod 600 ~/.ssh/config`) |
| Windows | `%USERPROFILE%\.ssh\config` (the built-in OpenSSH client reads it) |

## 1. Do not hang when the other side disappears

The problem: you are logged in to the Raspberry Pi, the Pi is switched off
(or the Wi-Fi drops), and the terminal freezes for good — no prompt, Ctrl+C
does nothing. By default ssh never checks whether the server is still there;
it waits for an answer that will not come.

Add this **at the end** of the file:

```
Host *
    ServerAliveInterval 5
    ServerAliveCountMax 3
```

| line | what it does |
|---|---|
| `Host *` | the lines under it apply to every host |
| `ServerAliveInterval 5` | when nothing has arrived for 5 seconds, ask the server "are you there?" (inside the encrypted connection). `0`, the default, means never ask |
| `ServerAliveCountMax 3` | after 3 questions in a row without an answer, close the connection |

Together: a dead connection ends by itself after about 15 seconds
(`interval × count`) with `Timeout, server … not responding`, and you get the
prompt back. On a flaky link raise the interval (`15` → ~45 s) so a short
drop-out does not log you out.

**Why at the end:** ssh takes the FIRST value it finds for each option,
reading the file top to bottom. With `Host *` last, a host block above it can
still set its own values; put first, `Host *` would win over all of them.

It applies to connections opened after the change — one that is already
open (or already frozen) does not pick it up.

Check what a host really gets, without connecting:

```
ssh -G raspberrypi | grep -i serveralive
```

## 2. Already frozen? The escape key

Press **Enter**, then **`~`**, then **`.`** — ssh closes the connection at
once and the terminal is yours again. Built into ssh, works without any
setting. (`Enter ~ ?` lists the other escapes.)

## 3. Optional, same place

```
Host *
    ConnectTimeout 10
```

`ConnectTimeout 10` gives up after 10 seconds when the host does not answer
at all (switched off, wrong network) instead of waiting for the system's
TCP timeout, which can be over a minute.

`TCPKeepAlive yes` is the default and is **not** the fix for the hang: it
works at the network level, with timeouts of hours, and says nothing about a
server that vanished a minute ago.

## Not covered yet

Connection sharing (`ControlMaster`), agent forwarding only for trusted
hosts, and "connect by the last octet" shortcuts are planned — see step 4 in
[PLAN.md](PLAN.md). They will land here, as a how-to, never in an installer.
