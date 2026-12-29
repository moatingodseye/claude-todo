# todo — a task queue Claude Code has to actually work

**A per-project task queue for [Claude Code](https://claude.com/claude-code), enforced by its hooks.**
Every prompt you send is recorded, Claude works the queue in order, and a turn cannot end while work
remains. Windows, one zip, one installer question — [download the latest release](../../releases/latest).

![The todo viewer: a tab per project, the live queue with the task in progress at the top](docs/img/todoui.png)

A small Windows tool that gives Claude Code a per-project task queue, and then **holds it to that
queue** using Claude Code's own hooks.

Without it, a coding session drifts: you ask for five things, four get done, one is quietly forgotten,
and you find out a week later. With it:

- Every prompt you send is **recorded verbatim**, so nothing you asked for can appear to have vanished.
- The session is **told the head of the queue** at the start of every turn — and nothing else, so it
  cannot skip ahead to the easy items.
- A turn **cannot end** while work remains, or while something you said has not been turned into tasks
  or dealt with. Claude gets refused and pushed back to the queue.
- When a task is finished it is **archived with a note** saying what was actually done, so "what
  happened to that?" always has an answer.
- When Claude needs you it **parks the task with a question**, and you answer it **in the window,
  against the task** — not somewhere up the chat.
- **You start and stop it.** A new session starts paused: say `resume` to set it going and `pause` to
  stop it. While it is paused the hooks say nothing and refuse nothing.
- A window shows every project's queue at a glance; pinning it on top is a checkbox.

This repository is where you get it and how you set it up.

---

## What you get

**One zip**, attached to the [latest release](../../releases/latest), so cloning this stays small.
Unzip it anywhere and run `install.cmd` from the project you want queued.

| file | what it is |
|---|---|
| `install.cmd` + `install.ps1` | the installer. One question, then it puts the binaries where you said and wires that project's hooks |
| `todo-cli.exe` | the client six of the seven hooks call. About 300 KB, and it needs nothing beside it |
| `todo-startup.exe` | the launcher. `SessionStart` calls this. Its only job is to make sure one server, one viewer and the browser relay are running, then exit |
| `todo-server.exe` | the resident server. It owns the database; nothing else touches it. **`sqlite3.dll` is inside the exe** |
| `todo-ui.exe` | the viewer — a small window showing every queue, optionally pinned on top. **Flutter's runtime and assets are inside the exe** |
| `todo-web.exe` | the same viewer in a browser, on port `8211` — see *Network* below. **The web build is inside the exe** |
| `todo-compact.plugin.json`, `.hooks.json`, `.register.ts` | the `todo-compact` mod, which the installer assembles — see *Compact after a done* |
| `unhook.cmd` + `unhook.ps1` | the escape hatch, if the hooks ever get in your way |
| `SKILL.md` | a short pointer. The guidance itself is inside the binary now — see *Claude is told how to drive it* |
| `SHA256SUMS.txt` | the checksum of the zip you downloaded, generated from that exact file |

### Exactly what these are

- **Native Windows 64-bit executables** (x86-64 / AMD64). Not scripts, not installers, not
  self-extracting archives.
- **Nothing is installed** in the Windows sense. No registry keys, no services, no scheduled tasks, no
  start-up entries, no `PATH` change. Files are written in the folder you nominate and the projects you
  wire, plus two in `%USERPROFILE%\.claude` for the `todo-compact` mod: one `env` key in
  `settings.json`, and `compact.json` if you had none. Run `unhook.cmd`, delete the folder, and the
  tool is gone.
- **No telemetry and no update check.** The one thing that goes out is git, to your own project's
  remote, and only a remote on your local network or one you have named `real` — see *Carrying a queue
  between machines*. What listens is set out under *Network*, next — read it, because one of the three
  is open to your LAN by default.
- **Built and tested on Windows 11 (x64).** Expected to work on Windows 10 x64; not tested, not claimed.

#### Network — what listens, and on what

| listener | where | when |
|---|---|---|
| `todo-server.exe` | `127.0.0.1` only, on a port the OS picks, behind a token | always. It is how the clients and the viewer reach the queue, and the token is so *other processes on your machine* cannot drive it |
| `todo-web.exe` | **every interface**, port `8211` (`TODOWEBPORT` changes it) | **whenever `todo-web.exe` sits beside the others** — `todo-startup.exe` launches it. It serves the viewer to a browser, so a phone or another computer on your LAN can watch and answer the queue |
| `todo-server.exe`, second socket | every interface, port `8210` | **only if you set `TODOREMOTE`** (`1` for 8210, or a port number). Off by default. For a Windows `todo-ui.exe` on another machine |

A browser through `todo-web` can do what the desktop window can — read the queues, add a task, drag,
tick, reply, switch a task off — and nothing else. Its WebSocket is accepted only from the page `todo-web`
itself served, addressed by IP, `localhost` or this machine's own name, so another web page you have
open cannot reach your queue. The credential the page presents is in its JavaScript and stops accidents,
not someone determined. **If you do not want the queue visible on your LAN, delete `todo-web.exe`** from
the tool folder, or let Windows' firewall refuse it when it asks; `todo-startup` treats a missing
`todo-web.exe` as normal.

**Why two clients — and why only one is in this zip.** `todo-cli.exe` and a Dart twin do the same job and speak the same documented
protocol, written independently in Rust and Dart. That is not indulgence: the `PreToolUse` hook runs
before *every* file edit and command, so the client's start-up cost is paid hundreds of times a
session, and having a second implementation is what catches the faults one alone cannot see. The Rust
one is what ships because it is measurably quicker — **median 44 ms against 81 ms**, 30 runs each.
The Dart client lives in the source tree and is built for the test suite and the benchmark; it is
deliberately **not** in this download, because the cross-check is a build-time technique and needs the
repository rather than the release.

**Why a server at all.** The database driver is a native library that cannot be linked into a program;
it has to be loaded at run time from a DLL sitting beside the exe. Put the database behind one resident
process and the clients need no driver at all — which is why `todo-cli.exe` is 292 KB rather than 9 MB,
and why the viewer carries no database driver either. The DLL still exists; it is packed **inside**
`todo-server.exe`, the one program that needs it, so nothing has to sit beside anything.

#### Linux, and why this release has none

This release is **Windows only**, and the Linux binary an earlier release carried is **withdrawn**.

It did not work. `package:sqlite3` asks the loader for the unversioned name `libsqlite3.so`, which on
Debian and Ubuntu exists only in `libsqlite3-dev`; a stock host has `libsqlite3.so.0` and nothing else,
so `todo --version` died on a nine-frame stack trace. The README claimed the ordinary `libsqlite3-0`
package was enough. That was wrong, and it was found only by running the shipped binary on a plain
Ubuntu 24.04 host rather than in the container it was built in.

Both faults are **fixed in the source**, and neither is shipped here, because the viewer is a native
Windows application and a Linux build without one has not been made. Everything the viewer shows is
available from `todo list`, so a Linux build is a reasonable thing to want — it is simply not what this
release is.

**Requirements:** 64-bit Windows, and Claude Code. That is all.

---

## Install

1. **Unzip** the release anywhere.
2. **Open an ordinary command prompt in the project you want queued** — the folder Claude Code opens.
3. Run the installer from wherever you unzipped it:

   ```
   C:\path\to\unzipped\install.cmd
   ```

It asks **one question**: which folder the tool should live in. It suggests the folder you unzipped
into, which is a perfectly good answer — everything the tool writes sits beside the exe, so it is
portable. Then it copies the binaries there, writes `configuration.json` next to them, and adds the
seven hook entries to that project's `.claude\settings.json`.

```
install.cmd                        ask, and wire the project you are standing in
install.cmd -To C:\todo            no question; wire the project you are standing in
install.cmd -To C:\todo -Global    no question; wire every project - see Per-project, not global
install.cmd -To C:\todo -NoHooks   binaries only, wire nothing
```

**Restart Claude Code** in that project. To queue another project, run `install.cmd` again from there;
it offers the folder you chose before.

**Then say `resume`.** A new session starts with the queue paused, and Claude is not held to it until
you do — see *Pausing and resuming*.

**Nothing is added to your `PATH`,** and nothing needs to be: every hook names the binary by its full
path, and the session-start hook tells Claude where the tool is. There is no `todo` command to type.

It is safe to re-run. It **replaces** its own hook entries rather than stacking a second copy, and it
leaves any hooks of your own in the same events exactly where they were. If your `settings.json` does
not parse, it refuses to touch it rather than overwrite it, and it re-reads what it wrote to prove the
file still parses afterwards.

To undo: **`unhook.cmd`**, from the project folder.

### Where it keeps things

- **One queue per project**, in `<your-project>\.private\todo.db`. Projects never share a queue. A queue
  an older version kept in `.claude\todo.db` is moved there the first time it is opened, and the old
  file is renamed `todo.db.moved`.
- **Put `.private/` and `.db/` in the project's `.gitignore`.** The tool does not edit that file for
  you; it says so at session start while either is missing.
- **Everything else beside the exe** — `registry.db` (which projects exist), `server.bin` (how to reach
  the server) and `viewer.bin` (the window's settings, such as its collapsed height). Nothing is hidden under your user
  profile, so a portable copy carries its own state.
- **A daily backup** of each queue, beside it, five generations kept.

`server.bin` and `viewer.bin` are binary rather than text on purpose, and it is not secrecy — the token
in there is no secret from you. It is that a text file invites being opened, and one stray line ending
saved back changes what it says. If either is damaged the tool reads it as absent and makes a new one.

### Carrying a queue between machines

`todo snapshot` copies the queue to `.db\todo.db`, commits that copy to a branch called `state` without
touching the branch you have checked out, and pushes `state`. At session start the tool fetches `state`,
and takes its copy of the queue only when that is newer than the one on this machine; the queue it
replaces is kept as `.private\todo.db.before`. If the remote cannot be reached, the copy is still
committed on this machine and the command says so, after waiting up to 90 seconds since 1.2.64; run it
again once the remote is back.

**It does not push your queue to a public host on its own.** A queue holds what you typed to Claude, so the
remote used is one named `real` if the project has it, and otherwise one whose push address is on your
local network: a private IP address, `localhost` or a path. With neither, as when `origin` is GitHub,
nothing is fetched or pushed, and the snapshot is committed on this machine only.

---

## Wire it into Claude Code

**The installer does this for you.** This section is what it does and why, for anyone who wants to
check its work or wire a project by hand.

Claude Code can run a command at certain moments — those are **hooks**. This tool is seven of them.
Nothing happens until they are added, and removing them turns everything off again.

### What each hook does

| hook | when Claude Code runs it | what the tool does with it |
|---|---|---|
| `UserPromptSubmit` | every time you send a message | Records your message verbatim, then prints one line naming the head of the queue. Claude Code puts that line into the conversation, so the session is told what it is supposed to be working on — and nothing else, so it cannot skip ahead. |
| `Stop` | when Claude tries to end its turn | Checks whether work is outstanding. If it is, the tool **refuses**, and Claude is handed the reason and pushed back to the queue. This is the part that makes the queue binding rather than advisory. |
| `PreToolUse` | before Claude edits a file or runs a command | Picks up a message you typed while Claude was working and **tells Claude about it at the next call**, along with any reply you left in the window. It does not refuse a call because a message is waiting; it did once, and that cost more than it saved. It **denies** a call in four cases only: a message of yours has been held up for three minutes, so the turn must end to deliver it; a task has just finished and the context is about to be compacted; another Claude session is working this queue and this one tries to start a task; or the edit is to a `next.md` the project has retired. In the first two, `todo` commands still pass. |
| `SessionStart` | when a session starts, resumes, or is cleared | Runs `todo-startup.exe`, which makes sure the server and one viewer are up, and **prints the guidance that tells Claude how to work the queue** — see below. **Never point a hook straight at a program that keeps running** — `todo-ui.exe` or `todo-server.exe`. Claude Code waits for a hook to exit *and* for its output pipe to close, and a program still running holds that pipe open for ever. That is a frozen session, and it is why `todo-startup.exe` exists. |
| `SessionEnd` | when a session ends | Tells the server this project is no longer being worked, so it can let go of the queue it was holding in memory. |
| `PostToolUse` | after a `git commit`, and nothing else | Adds the commit to the thread of the task in progress, so the task's history says which commit did it. The `if` filter means Claude Code starts the hook for a commit only; every other command pays nothing. |
| `PermissionRequest` | when Claude Code is about to show a permission dialog | Marks the project in the viewer as asking for permission, with the tool and the time. It **never answers the dialog**, and it prints nothing. |

`UserPromptSubmit` and `Stop` are the minimum. `PreToolUse` is what gets a message typed mid-turn to
Claude in seconds rather than at the end of the turn. `SessionStart` is where the guidance comes from, so
leaving it out means Claude is held to a queue nobody has explained to it. `SessionEnd`, `PostToolUse` and
`PermissionRequest` are housekeeping: leave them out and nothing is enforced any less.

### What goes in the `command` field, exactly

Seven commands, and nothing else. Quote the path if your folder has a space in it:

```
<your folder>/todo-startup.exe               for SessionStart   <- the launcher, no arguments
<your folder>/todo-cli.exe hook prompt       for UserPromptSubmit
<your folder>/todo-cli.exe hook pretooluse   for PreToolUse
<your folder>/todo-cli.exe hook stop         for Stop
<your folder>/todo-cli.exe hook sessionend   for SessionEnd
<your folder>/todo-cli.exe hook posttooluse  for PostToolUse
<your folder>/todo-cli.exe hook permission   for PermissionRequest
```

The whole file, if you are writing it by hand — change `C:/todo` to your folder. Note the **matcher**
on `PreToolUse`, so the gate only sees the calls that change things:

```json
{
  "hooks": {
    "SessionStart": [
      { "hooks": [ { "type": "command", "command": "C:/todo/todo-startup.exe" } ] }
    ],
    "UserPromptSubmit": [
      { "hooks": [ { "type": "command", "command": "C:/todo/todo-cli.exe hook prompt" } ] }
    ],
    "PreToolUse": [
      { "matcher": "Edit|Write|MultiEdit|NotebookEdit|Bash|PowerShell",
        "hooks": [ { "type": "command", "command": "C:/todo/todo-cli.exe hook pretooluse" } ] }
    ],
    "Stop": [
      { "hooks": [ { "type": "command", "command": "C:/todo/todo-cli.exe hook stop" } ] }
    ],
    "SessionEnd": [
      { "hooks": [ { "type": "command", "command": "C:/todo/todo-cli.exe hook sessionend" } ] }
    ],
    "PostToolUse": [
      { "matcher": "Bash",
        "hooks": [ { "type": "command", "if": "Bash(git commit*)",
                     "command": "C:/todo/todo-cli.exe hook posttooluse" } ] }
    ],
    "PermissionRequest": [
      { "hooks": [ { "type": "command", "command": "C:/todo/todo-cli.exe hook permission" } ] }
    ]
  }
}
```

If the file already exists, **do not replace it** — add these inside its existing `"hooks"` object and
keep whatever is there. Then check it parses, because a settings file that does not makes Claude Code
ignore *every* setting in it, silently:

```
Get-Content .claude\settings.json -Raw | ConvertFrom-Json
```

No output means it parsed. Restart Claude Code afterwards; settings are read when a session starts.

`SessionStart` fires on startup, resume, clear **and** compact, so it will run several times in an
afternoon. Every firing is cheap: the viewer takes a single-instance lock, so a later launch finds the
lock held, brings the window you already have to the front, and exits at once.

### Two things that will bite you if you use backslashes

**Use forward slashes in that JSON.** Hooks are run through a shell that **strips unquoted
backslashes**, so `C:\todo\todo-cli.exe` arrives as `C:todotodo-cli.exe` and fails with *command not
found*. Forward slashes need no escaping in JSON and work fine on Windows. This cost real time to
discover. The installer writes the path for you and gets this right.

**Use the full path, not a bare command name.** A hook's `PATH` is the harness's, not your shell's.

### Why `SessionStart` is `todo-startup.exe`, and never a program that keeps running

Claude Code waits for a `SessionStart` hook to **exit** *and* for its **stdout to reach EOF** before the
session becomes usable. `todo-ui.exe` does neither when it is the first copy to start: it takes the
single-instance lock and then runs, as a window should. Nor does `todo-server.exe`, which is resident by
definition.

So wiring `SessionStart` straight to `todo-ui.exe` hangs Claude Code on the first start after a reboot —
totally, not slowly. No output, no error, no timeout, and `/exit` does not work either, because the
shutdown path is also waiting on the hook. The session has to be killed. Once a viewer *is* running the
same wiring is instant, which is what makes this easy to miss: it only bites from cold.

`todo-startup.exe` is the answer, and **the reason is worth reading even if you never write a hook by
hand**, because the obvious version of this fix does not work.

It is not enough to spawn the long-running program "detached", with its own console and process group
and its standard handles pointed at nul. On Windows a child process **inherits its parent's inheritable
handles regardless**, and when the parent is a hook, one of those handles is the very pipe Claude Code is
reading. Setting the child's own stdio decides what the child *uses*; it does nothing about what the
child *inherited*. So the program keeps running, keeps holding that pipe, and the session stays frozen —
with the hook process itself long gone and its exit code a cheerful zero.

That fault cost five frozen sessions and three fixes that each looked right. `todo-startup.exe` clears
the inherit flag on its own handles *before* it starts anything, and it is the **only** program in this
release that starts another one — `todo-cli.exe` cannot, by construction. If you are building something
similar, that is the shape to copy: one small launcher that spawns and exits, and nothing else allowed
to spawn at all.

That is harder than it sounds, and getting it wrong looks like success. Redirecting the child's output
to nothing is not enough on Windows, and neither is giving it its own console: a caller that waits on
the *process group* still waits on a server that is resident by design. It took three measured attempts
to find that `CREATE_BREAKAWAY_FROM_JOB` is the flag that actually matters. The obvious
"simplification" of launching the window with `start` fails the same way — the window appears, so it
looks like it worked, and the session hangs anyway.

### Claude is told how to drive it

The hooks make the queue binding, but they do not tell Claude *how* to work it — and without that it
tends to leave every captured message sitting untriaged and then clear them with `drop`, which archives
finished work as if it had been abandoned.

**That guidance is printed by the `SessionStart` hook**, and Claude Code injects a `SessionStart` hook's
stdout into the session as context. So there is nothing to install and no path to configure: whatever
runs the hook prints it, and it cannot be missing or out of date, because it ships inside the binary
that enforces the rest.

It used to be a `SKILL.md` you copied to `~/.claude/skills/todo/`. That still works and does no harm,
but it is no longer needed, and the copy in this repository is now a short pointer. Three
byte-identical copies of one text was three chances for them to disagree, and none of them was
versioned with the tool.

### Per-project, not global

Putting the hooks in a project's `.claude\settings.json` means only that project is queued — which is
what the installer does. Put them in `%USERPROFILE%\.claude\settings.json` if you want every project
queued, but try one project first.

Scope decides one thing beyond which projects are queued: **whether you can get out.** Hooked into one
project, a hook that misbehaves kills only that project, and you can open Claude Code anywhere else and
run `unhook.cmd`. Hooked globally, every new session in every project is affected — including the fresh
one you would have opened to fix it. Then your way back in is `unhook.cmd` from a terminal with Claude
Code closed, or editing `settings.json` by hand.

---

## Using it

Queue work, and let Claude work it:

```
todo add "fix the drag handle so a mouse can grab it"
todo add "the archive should collapse like the queue rows do"
todo list
```

Claude then drives `next`, `done`, `question` and `block` itself as it works. You mostly type to Claude
as usual, and use the viewer.

This is what `todo help` prints. **RB in it is you**: the tool names its human by its author's initials.

```
todo - a per-repo task queue, worked in the order it was given.

  add       queue something at the tail of the list, or as a part of another task
  next      start the head task; refused if one is already in progress
  done      finish the task in hand, or one named by id, with a note on what was done; --next starts the head too
  block     block <a> <b>: a must be done before b (here or another repo); block <id> --on "<what>": it waits on something outside the queue; block <id> --until <when>: not before that time; --drop takes any of them back
  resume    un-park a question, or clear an --on or --until wait - it stays in its place
  bump      move a task to the head - RB's; --per <his message> when he asked for it
  drop      retire a task unworked, with an optional note saying why
  list      the whole queue, in order - for when the SHAPE is the question; next or current is the cheaper answer to "what now"
  current   the one-line summary the prompt hook prints - one line, and it needs no argument
  hook      answer a Claude Code hook: prompt, stop, sessionstart, pretooluse, sessionend, posttooluse, permission
  hold      renamed endturn - the old name works for one release
  help      this list; --help and -h do the same
  go        lift an endturn and re-arm the stop gate
  promote   turn a capture into real tasks, in your own words - one argument per task; --group makes them parts of one; --next starts the head too
  prune     trim archived work older than 90 days, or a given number, into plan/todo-archive-<date>.md
  future    work with no repo yet: list it, add to it, drop from it
  capture   record something said, verbatim, without deciding about it yet
  comment   add a remark to the thread on a task, without changing its state
  thread    read one task and everything said about it; marks RB's replies read
  needs     record that one task cannot be worked until another leaves the queue, here or in another repo; --drop takes it back
  archive   what has left the queue, completed or dropped, newest first - the dearest call there is; thread <id> is the cheap way to ask about one task
  version   which build this is; --version and -v do the same
  pause     renamed putback - the old name works for one release
  login     tell the server this repo is being worked, so it holds the queue open
  logout    tell the server this repo is finished with, so it lets the queue go
  fact      pin, list or drop a fact about where this repo stands - shown at every session start
  import    turn a next.md's unchecked lines into tasks, RB's into tasks for RB
  milestone add a milestone - a heading that closes itself when its work is done; --review makes it stop the queue for RB's review
  link      retired - a milestone is a heading: add --under it, or under <id> <milestone> --per
  plan      a heading and its parts as a plan file - "## Task N" per part, as the superpowers scripts read it; printed, or written inside the repo
  move      reorder a task among its siblings - only on RB's word, cite it with --per
  under     put a task under a heading, or back at the top - only on RB's word, cite it with --per
  turn      switch a task on or off - only on RB's word, cite it with --per
  review    turn a milestone's stop for review on or off - only on RB's word, cite it with --per
  stop      stop the queue until RB starts it: next refuses, the stop gate stops nagging - only on RB's word, cite it with --per; --endofday also queues the teardown tasks, which next still starts
  start     lift RB's stop - only on his word, cite it with --per
  endturn   let the turn end even though work remains, with a reason RB can see
  putback   put the task in hand back in the queue, unstarted, keeping its place
  question  park the task in hand, or one named by id, with a question for RB - his answer puts it back in its place
  snapshot  end of day: copy the queue to .db/todo.db, commit it to the state branch without a checkout, and push it with the repo
  unlock    end the lock of a dead session holding this repo, so the next session can work - only on RB's word, cite it with --per
  delivered Claude Code has delivered what it held for a session: empty that session's held list, which a drifted one needs; bare, it lists the sessions holding anything
  reopen    bring a finished or dropped task back from the archive, pending at the tail, with the reason it is not finished
  template  tasks that queue themselves: every n days, at the first call of each day, or at stop --endofday - add, drop and switch only on RB's word, cite it with --per; list shows them
  phrase    phrases watched for in Claude's replies, each with an action: note puts the sentence on the task in progress, tell also puts it in front of Claude - change only on RB's word, cite it with --per; list shows them
  adopt     replace this repo's queue with the snapshot at a git ref, older or newer, keeping one backup - only on RB's word, cite it with --per

The queue lives in <repo>/.private/todo.db, one per working copy.
Exit codes: 0 fine, 1 usage or refused, 2 the Stop hook holding a turn open.
```

**`--per` is how the queue's shape stays yours.** Claude may add and finish work, but it may not reorder
the queue, switch a task off or stop the queue unless it names the message of yours that asked for it.
Its one liberty is `bump`, for a task that is holding up other queued work.

### Pausing and resuming

The queue is either running or paused, and it is your word that changes it. Send a message that is
**only** `pause`, `stop`, `hold` or `end of day` and it pauses; only `resume`, `start` or `carry on` and it
runs again. "Please", "the queue" and "for now" may be added. A longer message is an ordinary one: *stop
using python* is about python. The viewer has the same switch on each project.

- **A new session starts paused**, unless another session is already working the project. Resuming,
  clearing or compacting a session carries on as it was.
- **Paused means silent.** Every hook prints nothing and refuses nothing. Your messages are still
  recorded, and are waiting to be sorted when you resume.

### The viewer

![The viewer: a tab per project, the live queue with the active task at the top, the always-on-top checkbox and collapse control in the header, and the archive collapsed underneath](docs/img/todoui.png)

`todo-ui.exe` opens a small window, docked top-left, showing a tab per project plus a `future` tab. It
deliberately **cannot** start, finish, block or drop Claude's work — a button that finished a task nobody
had worked would make the queue describe something that never happened. It can add, reorder by dragging,
switch a task off, answer a parked task, and tick off a milestone or a task that is yours rather than
Claude's.

The same viewer runs in a browser: open `http://<this machine>:8211/` on anything on your LAN. See
*Network* above for what that exposes and how to turn it off.

- **Always on top is a checkbox**, and it is remembered. Some people want the window pinned over
  everything; others find that maddening. Untick it and it behaves like an ordinary window.
- **Collapse** shrinks the window to the tabs plus the task actually being worked, which is the state
  worth having on screen all day. It measures the content it is collapsing to, rather than assuming a
  height — a blocked task with a long reason needs more room than a one-line active one, and guessing
  clipped it.
- **A closed row is two lines**, since 1.2.7: the instruction, and why it is not being worked. The
  conversation on a parked task used to be drawn whatever the row's state, and since the reasoning
  behind a block belongs in a comment rather than in the reason, one parked task could fill the
  window. The reply box stays visible either way — a question you can only answer after expanding is
  a question with no box.
- **One window, however many sessions.** The viewer takes a single-instance lock, so a second launch
  raises the window you already have and exits. This matters if you open several terminals, or wire the
  hook globally rather than per project: without the lock you get a window per session.
- **The tab strip scrolls** — mouse wheel over it, or the chevron that appears at either end when
  there is something that way. Before 1.2.11 it was already a scroll view with no way to drive one,
  so the only route to a tab off the right-hand edge was to widen the window.
- **Only a live tab carries content**, since 1.2.20. Every registered project gets a tab, the ones
  with a session running sorted first, but an idle tab holds nothing until you click it — and the
  click is what asks for it. With a dozen registered repos that is the difference between the window
  being pushed every queue on the machine and being pushed the one you are looking at.
- **The `future` tab sits at the end of the active group**, since 1.2.20 — after the last live
  project, before the first idle one, rather than dead last past every tab holding nothing. It is
  reached by habit, so it does not move when a session starts or stops.
- **An archive travels only once you expand it**, since 1.2.20. An archive is fifty retired tasks
  each carrying a note written to be read months later — the largest part of a queue — and it sits
  behind a collapsed chevron nearly all the time. The count still travels whatever happens, because
  the collapsed line is built from it and without it there would be no row left to click.
- **Copy, on an open row.** A task copies its id and the reasons it is not being worked; an archive
  entry copies its **note**, which is the part worth pasting. The thread on a parked task and a
  hold's reason are ordinary selectable text. Rows are not, deliberately: one pointer-drag cannot
  both sweep a selection and reorder a task, and reordering won.

#### Grouped tasks, since 1.2.8

One instruction is often several pieces. `todo promote --group "<the whole thing>" <id> "first"
"second"` makes a **heading with parts under it** rather than several unrelated tasks, and
`todo add "<text>" --under <id>` adds one later.

- Parts are **indented** and numbered `#44.1`, `#44.2` — a label derived from their place in the
  group. Every command still takes the real id, printed beside it, because that label moves when a
  sibling is dropped.
- A heading carries **two controls**: a fold on its far left that hides the parts, and the ordinary
  chevron that expands its own text. Folded, it says how many parts there are and how many are done.
- **A folded heading still shows a parked part**, since 1.2.20. Folding used to hide every part under
  it, a part carrying a question included, and the reply box lives on the row — so the queue went on
  telling Claude it was awaiting your answer while the window had nothing you could answer in.
  Folding hides detail, and a question waiting on you is not detail. Quiet parts fold away as before.
- **The parts are the work.** `next` hands them over one at a time and never the heading, and the
  heading closes itself when the last part is retired. Dropping a heading takes its parts with it.
- Park a heading with `question` and its parts stop being startable, saying `waits on #44` — a group
  whose premise is in question is not work to get on with.
- **Groups nest.** A part can be a heading with parts of its own, and a heading that is switched off
  switches off everything under it.

#### Milestones

A **milestone** is a heading with a flag: a label such as `v1`, with the work that makes it up as its
parts. It **closes itself** when its last part is finished, and by default nothing stops for it.

```
todo milestone "v1"                  a milestone at the tail, as add puts a task there
todo add "write the notes" --under 40   a part of milestone #40
todo milestone "v2" --review         one that stops the queue for your review
```

- **With `--review`, the queue stops there.** Nothing after it can be started while it is open. When its
  last part is finished it parks instead of closing, with *"Milestone v2 reached. Review, then tick it to
  let the queue past."*, and the `Stop` gate lets the turn end.
- **Only you let the queue past.** Tick it in the viewer, or answer in its reply box. Claude's own `done`
  or `drop` is refused until you have replied, so the session that was stopped is never the one deciding
  to go on. You can turn the stop on or off for an existing milestone from its menu in the viewer.
- **An empty milestone** is a placeholder. It stays until something goes under it, or you tick it.
- **In the viewer** a milestone is a divider across the queue — a flag and the label in bold, with its
  parts indented beneath it like any group.

Before milestones became headings, `todo link` and `add --for` tied tasks to one. Both are retired, and
an older queue is converted when it is opened.

#### Tasks for you, facts, and importing a list

- **`todo add "<text>" --rb`** queues a task for **you**, not Claude. It holds its place in the order,
  `next` never hands it over, and you tick it off in the viewer when it is done.
- **`todo fact <key> "<value>"`** pins one line about where the project stands — what is live, what was
  last released, a decision not to revisit. Every fact is printed at the start of every session, so a
  fresh session knows it without being told. `todo fact` lists them; `todo fact <key> --drop` removes one.
- **`todo import next.md`** turns the unchecked `- [ ]` lines of a markdown to-do list into tasks, at
  the tail and in file order — a one-off for moving an old list into the queue. A line under a heading
  that says `RB` becomes a task for you: the tool names its human by its author's initials.
- **`todo template`** holds tasks that queue themselves: every so many days, at the first call of each
  day, or when you end the day. There is no timer; it is checked when the queue is next used.
- **`todo phrase`** holds phrases to watch for in Claude's replies, such as *just in case*. Each one either
  notes the sentence on the task in progress, or also puts it back in front of Claude. A new queue
  has none; add them in the viewer, or ask Claude to.

### Answering a question, in the viewer

When Claude needs a decision it parks the task with `question`, in at most 200 characters, with the
choices labelled A and B. The viewer gives you a box to answer it **against the task**, rather than in
the chat, and your answer puts the task back in its place in the queue:

- Your reply is attached to the task, so there is no doubt which of five parked things you meant.
- The `Stop` gate will not let the turn end while a reply is unread, so an answer cannot be missed.
- `todo thread <id>` is how Claude reads it - it prints the task itself, live or archived, with everything said about it - and reading marks it read.

This is the difference between "I said something about that somewhere above" and an answer filed
against the thing it answers.

### Three things stop a task, and they do not look alike

They used to. All three were drawn in the same amber, and two of them were worded alike, so a
dependency that would clear itself read exactly like a question waiting on you. Since 1.2.6 the test
is **who has to act**:

| | colour | the row says | who acts |
|---|---|---|---|
| **question** | amber | the question itself | **you** — answer it in the box under the row |
| **hold** | rose | `hold: A or B?` | **you** — the whole project has stopped, and this question belongs to no single task |
| **waiting** | slate, deliberately quiet | `waits on gaia #34` | **nobody** — it clears when the other task leaves its queue. A task can also wait on something outside the queue, or for a time of day |

A task can be two of these at once — parked *and* waiting on something — and the row then shows both,
each in its own colour, rather than picking one. The header counts questions and holds separately, and
a project stopped on either marks its tab, so you can see it without selecting it.

---

## How it works

### The states a task moves through

| state | meaning |
|---|---|
| **thinking** | captured verbatim from something you said. Not work yet — nobody has decided anything about it. |
| **next / 2nd / 3rd…** | queued work, in the order you gave it. |
| **active** | being worked. Only ever one at a time, enforced by the database, not by good intentions. |
| **question** | parked with a question for **you**, and nothing else. `todo list` calls it blocked. |
| **waiting** | queued, but held up by another task — here or in another project — or by something outside the queue, or until a set time. |
| **off** | you have held it back. *Not yet*, rather than *never*. Sorts to the bottom and is skipped. |
| **milestone** | not work itself: a heading that closes when its parts are done, or stops the queue for your review if you asked it to. |

Finished and abandoned work leaves the queue and lands in an **archive**, marked `done`, `zapped` or
`moved`, with a note. The viewer shows it, collapsed, below the live list.

### Capture, then decide

Everything you type is recorded before anyone judges it. That is the point: a receipt, not a
commitment. A capture can never become the next task by itself and is never announced to Claude as work.
In the same turn it is either **promoted** into a properly worded task, or marked `done` with a note if it
was a question or a remark that has been dealt with. Either way it can be found again.

**Promoting takes as many tasks as the message contained**, in one transaction:

```
todo promote 42 "put the debug lines back" "use a flag instead of commenting out"                "check it in the debug classes" "cure the propagate problem"
```

One paragraph routinely carries four or five separate pieces of work, and one fat row called "do what
was asked" is a capture wearing a costume. Splitting is also how you see that the message was
understood: five rows say what one row cannot.

New instructions go to the **tail**, not the head. That is deliberate, and it is the whole premise —
you interrupted with something new, and the thing being worked when you interrupted must not be the
thing that gets forgotten.

**The `Stop` gate is what makes sure of it.** A turn cannot end while a message of yours is untriaged.
An earlier version also refused every edit until the message was sorted; that was 122 refusals in two
days, each a wasted round trip, so now Claude is told about the message and the turn is held instead.

### The stop gate

At the end of every turn, Claude Code asks the tool whether it may stop. The tool refuses if anything is
outstanding — work in progress, work merely queued, a message still sitting untriaged, or a reply of
yours that has not been read — and Claude is handed the reason and pushed back to the queue.

It also **reads the session transcript**, here and before each edit or command, to catch the messages you
typed while Claude was already working. Claude Code does not raise the prompt hook for those, so without
this they never reached the queue at all.

That has to be escapable, so:

- **Pausing.** Say `pause` and the gate stands aside until you say `resume`.
- **A hold.** `todo endturn` lets a turn end with work outstanding. Your next message lifts it, so a hold
  ends a *run*, not the feature. A hold with a reason is a question, so the viewer shows it with a box
  to answer in: what you type is recorded exactly as a typed message would be, and the hold lifts.
- **A stand-down.** After several consecutive refusals with nothing completed, the gate gives up and
  says so — a task that genuinely cannot be finished must not trap the session forever. Any completion
  resets the count, so a queue that is moving is never capped.

### Compact after a done, since 1.2.35

A long queue worked in one session fills the context with the detail of tasks already finished. With
compaction switched on, each finished task is a chance to shed it: **after a `done`, the context is
compacted if it is big enough to be worth it, and the next task starts without anyone typing.**

It needs two halves, because a hook alone cannot do it. While work is queued the `Stop` gate refuses
every attempt to end the turn, so the whole queue drains in one turn and there is never a moment
between tasks to compact in. So:

- **todo's half**, in the binaries. After a `done` — a real completion, not a `drop` and not your
  tick in the viewer — the `Stop` gate lets the turn end **once**, and leaves the finished task's id in
  `<project>\.claude\compact-<session>.due`. It does that only when there is work to carry on with,
  nothing you said is untriaged or unread, and the mod has said it is alive in *this* session. Any of
  those missing, and the gate refuses exactly as it always has.
- **The mod's half**, `todo-compact`, a Claude Code mod. When the turn ends it reads that file;
  if the context is over `minPercent` of the window it compacts, and then — **always, on every path,
  error included** — it submits a `[todo-compact]` prompt that starts the next turn and carries on with
  the queue. todo knows that prompt for machinery and does not record it as yours. If no turn starts from
  it the mod sends it again, up to four times, and not at all once you have paused the queue.

Each session has its own pair of files, so two sessions in one project do not take each other's turn.

**A missing or broken mod costs the compaction, never the flow.** Without it, there is no
`compact-<session>.alive` for the session, and the queue drains in one turn as before. A mod that fails after saying it is
alive costs one quiet turn end, because the gate clears the flag itself rather than trusting the mod to.

**The switch is a file**, read on every use by both halves:

```json
{ "enabled": true, "minPercent": 10 }
```

`<project>\.claude\compact.json` for one project; since 1.2.37, `%USERPROFILE%\.claude\compact.json`
for every project on the machine. A project with its own file uses that and only that, so
`{ "enabled": false }` turns one project off under a machine-wide on. Missing or unreadable is off.
At or below `minPercent` (default 10) a compaction costs more than it saves, so the mod carries on
without one. Every compaction or skip is one line in `<project>\.claude\compact.log`:

```json
{"at":"2026-10-18T09:35:31.485Z","task":"644","step":"skipped","tokens":52258,"percent":5,"min":10}
```

**What a compaction loses** is the detail of earlier tasks. Anything the next task needs belongs in
`todo comment` before the `done`.

#### Installing the mod

**Since 1.2.38 the installer does this for you.** The release zip carries the mod's three files
(`todo-compact.plugin.json`, `todo-compact.hooks.json`, `todo-compact.register.ts`). `install.cmd`
builds them into a `todo-compact` folder beside the binaries, then sets `CLAUDE_CODE_PLUGIN_DIRS` in your
user settings so every new session loads the mod. If that variable already names other mods, the
installer leaves it alone and tells you what to add. It also writes `compact.json` with compaction
switched on, but only where no such file exists yet. `unhook.cmd` takes the mod out again. Restart
Claude Code afterwards.

By hand, for an older release or a setup of your own: the mod is three files in this repository,
under [`mod/todo-compact`](mod/todo-compact) — a manifest, a hooks list, and `register.ts`, which
Claude Code loads as it is. Without it the todo half is inert and changes nothing.

1. **Copy the folder** `mod/todo-compact` anywhere — beside the binaries is a good place — keeping
   its `.claude-plugin` and `hooks` subfolders.
2. **Name that folder in `CLAUDE_CODE_PLUGIN_DIRS`**, in the `env` block of
   `%USERPROFILE%\.claude\settings.json` — backslashes doubled, as JSON needs:

   ```json
   { "env": { "CLAUDE_CODE_PLUGIN_DIRS": "C:\\todo\\todo-compact" } }
   ```

   Keep whatever else that file holds; add the key to an existing `env` block rather than a second one.
   It has to be the user settings: the engine does not read this key from a project's.
3. **Switch it on**, for every project or for one: `{ "enabled": true, "minPercent": 10 }` in
   `%USERPROFILE%\.claude\compact.json`, or in `<project>\.claude\compact.json`.
4. **Restart Claude Code.** The mod writes `<project>\.claude\compact-<session>.alive` when a session starts;
   that file appearing is how you know it loaded. The first `done` after that should add a line to
   `compact.log`.

To turn it off, set `"enabled": false` or remove the `CLAUDE_CODE_PLUGIN_DIRS` entry — either alone is
enough, and the queue goes back to draining in one turn.

### Housekeeping

The archive is trimmed by **age, not row count** — a busy week must not evict a quiet month. It
happens on an ordinary command, at most once a month, with no daemon and nothing scheduled. What is
trimmed is written to `<project>\plan\todo-archive-<date>.md` first, and if that file cannot be written
nothing is trimmed. Each queue is also backed up daily, using SQLite's own consistent-snapshot mechanism rather than a file
copy.

---

## What has been tested

**About 1,400 automated tests** (some 1,200 for the command line and server and 200 for the viewer,
counted 2026-12-29), and more for the Rust client and the `todo-compact` mod. They are aimed at the paths that actually run rather than at a coverage percentage:

- **The hook contracts**, driven as real processes rather than function calls — because the agreement
  with Claude Code is *"exit 2 with the reason on stderr"*, which is a claim about a process. Tests
  cover the exit codes, the stdout/stderr split, and that a hook never emits housekeeping on either.
- **The stop gate**: that it refuses on in-progress *and* pending work, that it stands down rather
  than wedging a session, that progress re-arms it, that `hold` and `go` work through a real process,
  and that held-back or merely-captured work does not hold a turn open.
- **Capture**: that a prompt is recorded verbatim, that seven kinds of malformed payload record
  nothing and still print the queue line, and that the tool's own harness notifications are not
  mistaken for something you said.
- **The database**: that the one-active-task rule is enforced by a constraint rather than by care,
  that any number of tasks can be parked at once while still only one is in progress, that a queue
  built by an earlier version has its constraint migrated in place on the next open,
  that reordering is atomic, that a queue created by an older version is migrated in place, and that
  a backup can be **reopened and read back** — a backup that cannot restore is worse than none.
- **The viewer**: that what the model reports reaches the screen, that an empty window and a broken
  one look different, and that a click asks for the right change with the right arguments.
- **Both clients against the same contract.** The Dart suite drives the *built* Rust binary as a real
  process, so the two implementations cannot quietly diverge. That has already caught two faults this
  pair alone could find: the Rust client still reading the old endpoint file on the day the format
  changed, and the same client hanging any caller that waits on its process group.

Beyond the automated tests, these have been exercised by hand, though not all of them for every release:

- **The hooks driven in a live Claude Code session** — the queue line injected into a real prompt,
  the stop gate refusing a real attempt to end a turn, and the viewer opening from a cold start without hanging the session.
- **The whole release unzipped and installed as a stranger would.** Unzip to one folder, run
  `install.cmd` into a second, against a third project that already had unrelated hooks and settings of
  its own: our hooks were added, the unrelated ones survived, a second run produced no duplicates,
  `unhook.cmd` then removed exactly ours, and the installed copy ran standalone — starting its own
  server and viewer and writing its own state beside itself.
- **`--help` and `--version` run from a directory the user cannot write to** (`C:\Windows\System32`),
  because those are the first commands anyone runs and neither must need a queue. They are answered
  before the tool opens SQLite at all, which is what makes that true rather than merely likely.
- **The `PreToolUse` gate driven against real command lines**, not invented ones. When it still refused
  edits over an untriaged message its allow-list was wrong four times over, and each fault was found by an
  ordinary command being refused, not by reading the code.

---

## Known limits — read this bit

Being straight with you about what it does not do:

- **This release is Windows only.** The viewer is a native Windows application, and no Linux build is
  published — see [Linux, and why this release has none](#linux-and-why-this-release-has-none). macOS is
  not built.
- **Messages typed mid-turn arrive late, not never.** Claude Code raises the prompt hook for a *new*
  message only, so anything you type while Claude is already working is invisible to it at the time. The
  tool reads the session transcript at Claude's next edit or command, and again at the end of the turn, and
  picks those messages up there. Claude Code can also hold a message back for minutes; after three, the
  tool makes the turn end so that it is delivered.
- **A hook that can refuse a call can get in your way.** `PreToolUse` refuses in only a few cases (see
  *What each hook does*), it fails open — any error and the call is allowed — and `unhook` removes it.
- **It cannot make Claude competent**, only orderly. It stops work being forgotten or declared
  finished early. It does not check that the work was any good.
- **The queue is per working copy.** Two clones of one project have two separate queues.
- **Nothing is encrypted.** Task text sits in a local SQLite file in plain text. Do not put secrets in
  a task.
- **The browser viewer is on your LAN by default.** `todo-web` listens on every interface, port `8211`,
  over plain HTTP, and the credential it checks is in the page's own JavaScript. Anyone on your network
  who can reach that port can read your queues and add to them. Delete `todo-web.exe` if that is not
  acceptable — see *Network*.

---

## If the hooks ever get in your way

From an ordinary command prompt, with Claude Code **closed**, in the folder of the project you want
unhooked:

```
cd C:\your\project
C:\path\to\unzipped\unhook.cmd
```

— from the folder you unzipped the release into. The installer copies only the binaries, so keep that
folder, or unzip the release again when you need it.

It needs nothing but Windows PowerShell — no Claude Code, none of our binaries, no toolchain. That is the
point: if the hooks have made a session unusable, the way out must not depend on any of them.

It removes **only** the individual hook entries that run our binaries or the viewer, from this project's
settings and the global ones. Hooks of your own in the same sections are left exactly as they are, and
a settings file it cannot parse is reported rather than rewritten.

You can also just delete the `hooks` block you added, or move the binaries out of the way.

---

## Licence

See [LICENSE](LICENSE). Short version: **use it at your own risk.** It is provided as-is, with no
warranty of any kind, and the author is not liable for anything that happens as a result of using it.
