# Features

This page describes how the `plastic` command behaves. `plastic help` lists every command, and
`plastic help COMMAND` prints one command's usage.

## One command, direct results

`plastic` prints a result and stops. It asks no question and makes no model call. A result is
rows of label and value, followed by two lines:

```text
next: plastic status
because: it needs no argument and names the rest
```

The `next:` line names the command to run now. The `because:` line gives the rule that chose
it. These two lines carry the order of steps.

## The same result as data

Add `--json` to any command except `install`, `update`, `rollback`, `uninstall` and `hook`.
The command prints its rows as a JSON document. The keys are stable, so a script can read them.

## Scope

A command works on one store. A project named with `--project SLUG` wins. With no name, the
project whose repository holds the current directory wins, and an inner repository beats an
outer one. With neither, the global store answers.

## Session commands

| Command | Result |
| ------- | ------ |
| `plastic status` | The work of every store, by group. |
| `plastic graph resume [--stores a,b]` | Where each named project's work stopped, and what runs next. |
| `plastic graph lapsed [--stores a,b]` | Each intent in agent delivery whose driver claim or node claim lapsed, with the node, the agent, the session and the last renewal, and the command that restarts the first. It renews no claim. |
| `plastic worktree closed [--stores a,b]` | Each code worktree that a done or abandoned intent left on disk, with its branch, repository, store and intent, and the steps that remove it and delete its branch once it is merged. It changes no row and renews no claim. |
| `plastic next` | The next action in one line, with the rule behind it on the `because:` line. |
| `plastic project list` | The registered projects with their paths, and `(no store)` for one whose store folder is missing. |
| `plastic project load [SLUG...]` | A short digest of each named project, or of the call's own store: its store and repository paths, the `AGENTS.md` and `README.md` to read, the intents in progress with the best passages of the retrieval graph for each (at most 3 intents and 2 passages each, on `context:` lines), the count of open intents, the last 3 deliveries and, for a project with a repository, an architecture line that leaves to the agent whether the repository holds code. A `then:` line says what to check, start and keep, and no `next:` line follows, because the next work waits for the owner. A new session in a project is told to run it first. |
| `plastic project new SLUG PATH` | Registers a project in `projects.yml`, keeping every other line, and leaves its store ready for `plastic intent new`. |
| `plastic project links` | Lists each link whose local end names an intent or a ruling the store lacks, and prints the count. |

`continue` and `next` read the same frontier: the ready intents. An intent is ready when every intent
it needs, by a `needs` link, is done or abandoned. `plastic intent link ID needs OTHER` writes the
link. With no ready intent, both name the first active intent instead.

## Auto mode

| Command | Result |
| ------- | ------ |
| `plastic intent start ID` | Sets a future, open or parked intent in progress for guided work, and prints its code worktree and branch. The agent makes the worktree at the printed path on the printed branch. A done or abandoned intent fails and offers `plastic next`, and an archived one fails and offers `plastic intent unarchive ID`. The calling session becomes the driver of the intent. Another session's live driver claim, renewed within 15 minutes and not ended with its session, refuses the call with exit 3 and names that session; `--take-over REASON` takes the claim on the owner's word and writes the old and the new driver to the work log. |
| `plastic intent auto ID` | The same start, for agent delivery: the agents settle the What, Why and How, and run `plastic intent approve ID` themselves when the `because:` line of `plastic intent spec` names it. It takes the driver claim and `--take-over REASON` as `plastic intent start` does. |
| `plastic intent park ID REASON` | Parks an intent in progress with the reason it waits. `plastic intent start ID` resumes it and keeps the reason. |
| `plastic intent end ID REASON --owner` | Closes an intent whose three review rounds are used and not accepted as done, on the owner's word. It writes one `closed_by_owner` work log line, `Closed by the owner: REASON`, and the completion row names `owner` as its judge. Every other check of the close still holds, such as the recorded delivery and no live node. A reason without `--owner`, or `--owner` without a reason, exits 2. A round left or an accepted verdict is refused with exit 3, and nothing is written. |
| `plastic intent grant ID REASON --owner` | Grants one extra review round, on the owner's word, to an intent whose review rounds are used and not accepted. It writes one `granted` work log line with the reason; each line adds one round, and a call while a round is left is refused. Without `--owner` it exits 2 and writes nothing. |
| `plastic intent handover ID FOLLOW_UP REASON --owner` | Hands the last gap of an intent whose review rounds are used and not accepted to the follow-up intent FOLLOW_UP, on the owner's word, so `plastic intent end ID` can close the intent as done with no revert. It writes one `handed_over` work log line that names the follow-up and the reason, and offers `plastic intent end ID`, or `plastic intent start ID` while the intent is parked. The end does not wait for the follow-up, and it still needs the recorded delivery. A later `plastic intent grant` ends the handover, so the end needs an accepted verdict again. A missing intent or follow-up fails with exit 1. A follow-up that is the intent itself or is abandoned, a round left, an accepted review and a second handover are refused with exit 3. Without `--owner` it exits 2 and writes nothing. |

`plastic intent new` writes a future intent. Its Why and its How begin when it starts: a future intent
refuses with exit 3 each command that writes them, such as `plastic intent rule`, `plastic intent spec --from`,
`plastic intent approve`, `plastic node add` and `plastic intent report`, and names `plastic intent start ID`
as the next step, or `plastic intent auto ID` for agent delivery. The refusal is the owner's step: the owner
decides whether to start, and in which mode. `plastic intent spec ID`, `plastic next` and `plastic graph resume`
offer the same start.
`plastic intent start` and `plastic intent auto` run no version control command: they print the
worktree, and the agent makes it. They end on `plastic intent spec ID` while the spec is unsettled or
the go-ahead that `plastic intent approve ID` writes is missing, and on `plastic intent brief ID`
otherwise. `plastic intent spec` offers `plastic intent brief ID` once the go-ahead exists. Before it,
the spec offers no command: in guided work the owner gives the go-ahead, and in auto the agents record it. A node claim, taken with `plastic node claim ID NODE --agent NAME`, names the session that works a node and the agent that runs it; a claim without `--agent` exits 2. It
refuses, with exit 3, an intent that is not in progress or without the go-ahead, and a node that
is blocked, held or capped; it offers `plastic next` for a done or abandoned intent. A claim whose
`--agent` differs from the environment variable `PLASTIC_AGENT` fails with exit 1, and each command
renews only the claims of the agent `PLASTIC_AGENT` names.

## Drive a graph from any harness

`plastic graph ready ID --json` lists the ready nodes as fields, and `plastic node claim ID NODE --json`
returns `result.packet`: the node, its criterion, its input paths, the stored output of each node it needs, the
rulings in force, the spec's constraints, what the lists left out, and the path of its schema file. `plastic node done ID NODE TEXT --output PATH` stores a file of JSON as
the node's output and refuses a file that is not JSON. `plastic graph check` finds a schema file that
names no live node and prints a `hand edit:` line for each finding no command repairs. A node added with
`--deadline MINUTES` that stays claimed longer than that is listed by `plastic graph ready` on an `overdue:`
line and under `result.overdue`, for the driver to check on its worker; Plastic moves no node for it. [Drive a graph from any harness](drive-from-any-harness.md) shows the loop.

## Rulings and revisions

| Command | Result |
| ------- | ------ |
| `plastic intent rule ID "TEXT"` | The next owner decision, numbered in order (`D1`, `D2` and on) and printed as `D3: TEXT`. A text that begins with its own number, such as `D3: TEXT`, is stored without it. `--adds D3` writes the next addition to it, `D3.1` and on. `--rewrites D3` replaces its text and removes its additions; the work log keeps the old text. No number is used twice. A future intent refuses with exit 3 and offers `plastic intent start ID`. |
| `plastic intent revise ID "LINE"` | The intent's new What, and its new Why with `--why "TEXT"`. `--dry-run` prints the change and writes nothing. |
| `plastic intent note ID "TEXT"` | One line under `## Notes` in the intent's outcome.md, as `- Note: TEXT`. `--kind Note` (the default), `Review`, `Commit` or `Report` names the line. `--kind Merged`, `Committed`, `Delivered`, `Pull request`, `Approved`, `Reverted` or `Abandoned` writes the line under `## Verification` instead, and a line not in its form fails with exit 1. The kind is matched in any case. |
| `plastic intent spec ID --from FILE` | The whole spec.md, written from the file as its new revision. A file that lacks a section of the layout fails with exit 1 and names it, and a future or closed intent refuses with exit 3. |
| `plastic intent outcome ID --from FILE` | The summary of outcome.md, the text between its title and its first section, replaced by the file. The title and every section stay. A file that is empty or holds a heading fails with exit 1, and a closed intent refuses with exit 3. |

`intent revise` writes the new What and Why into the intent file, and its work log line keeps
the old What and Why. A done or abandoned intent refuses with
exit 3.

## Preview a change with --dry-run

Eight commands take `--dry-run`. It runs the whole call in a disposable copy of the store
and its home files, prints each file the call would add, change or remove, and ends with
`preview complete; the original store was not changed`. The `next:` line is the same call
without `--dry-run`. A store that holds a link to a folder is refused, because the copy
could not hold it safely.

| Command | What the preview shows |
| ------- | ---------------------- |
| `plastic edge remove ID FROM TO --dry-run` | The work graph rows the removed edge would change. |
| `plastic node remove ID NODE --dry-run` | The node and edge rows the removal would delete. |
| `plastic intent unlink ID KIND TARGET --dry-run` | The links the removal would delete. |
| `plastic intent archive (ID \| --older-than DATE) --dry-run` | The files the archive would remove, and the rows it keeps. |
| `plastic intent unarchive ID [--dry-run]` | The archived directory restored exactly as archived. |

`plastic store sync up`, `plastic store sync down`, `plastic intent revise` and `plastic store backup` keep their own previews. `plastic store backup --live` prints each line of the backup's `backup.log` as it is written. `plastic store backup purge` (with `--older-than`, `--all` or `--failed`) and `plastic store backup restore` take `--dry-run` and list what they would delete or put back. A restore ends with a line that tells the agent to ask the person whether to run `plastic store sync down` or `plastic store sync up`, and it offers no command.
`plastic uninstall --dry-run` lists every path the uninstall would remove or change.

## Install into a harness

| Command | Result |
| ------- | ------ |
| `plastic init` | Lists the harnesses found on this machine, every one picked, and installs Plastic into each one the person picks. |
| `plastic install` | Copies the core files into the home and makes the global store. `--reinstall` copies them again and syncs every harness Plastic is installed into. |
| `plastic uninstall` | Lists the harnesses Plastic is installed into, picked, and removes from each picked one exactly what its record lists. |

A harness counts as found when its settings folder is in the home or its program is on the
`PATH`. Both lists use the [choice screen](../help/choice-screen.md): from inside an agent the
call prints the numbered list and stops, and the agent runs `plastic init ANSWER` or
`plastic uninstall ANSWER` with the person's answer. Plastic writes only into a harness the
harness registry holds. Each install writes a record under `~/.plastic/installations/`, one
file for each harness, that lists the files, hooks, settings entries and instruction sections
it wrote. The uninstall reads that record, so the person's own settings entries stay. Only the
main session runs Plastic's hooks. After an install into Codex, open `/hooks` in Codex and
trust the changed hooks.

## Installer commands

`plastic install`, `plastic update`, `plastic rollback` and `plastic uninstall` run the
installer scripts as child processes. A script that exits 3 makes the command exit 3, and any
other failure exits 1. See [INSTALL.md](../../INSTALL.md).

## Settings

`plastic config list` prints every setting with its value, `plastic config get KEY` prints one,
and `plastic config set KEY VALUE` writes one into the settings rows of `~/.plastic/plastic.db` and prints `~/.plastic/config.yml` from them. The one-time import of an older `config.yml` resolves YAML anchors and merge keys to plain values, and the printed file holds none. A `config.yml` edited by hand after the print is refused: move it aside, then run `plastic config set KEY VALUE` to print it again. `plastic config` shows
the on/off settings on a choice screen. Each takes `--harness NAME` to work on the settings of one
harness, and refuses a name the harness registry does not hold. See the
[page of `config`](../reference/commands/config/README.md).

`~/.plastic/config.yml` is printed from the settings rows. It shows the settings you changed, in a
`global` section and one section per harness, and holds no anchors:

```yaml
global:
  runner:
    stop_hook: true                  # Keep working while a node is ready
  backup:
    daily: true                      # Keep 24 hours of backups, with two copies a day
harnesses:
  codex:
    agents:
      models:
        plastic-executor: gpt-5.5    # One agent's model under Codex
```

A sync always reads the Markdown notes and the graph of each intent. Under `resources/`, it reads
`output/reports` and `output/files` by file type, Markdown and HTML unless `sync.types` names others,
in `output/reports` only a report recorded with `plastic intent report ID PATH` or one that
`reports.mandatory` names, the `references` folder when `sync.references` is on, and never `tmp`. A
file of a type not yet named is skipped once, with one line that gives the `plastic config set
sync.types` command to include it. `plastic init` offers images and videos picked. Tool output,
packets, plans and notes go to `resources/tmp`, and copies of outside material go to
`resources/references`.

Several sessions on one store could make `plastic store sync up` report a false conflict: a command
of another session has written its rows and not yet printed its files. So every call that prints
files, both syncs and `plastic intent repair` take turns on one lock of the store, always. A call
waits up to 60 seconds for the lock, then stops with exit 1 and names the lock file. A dry run
takes no lock.

With `backup.daily` on, each store keeps 24 hours of backups instead of three days. The first
Plastic command or hook of the day copies the databases of every store as the start-of-day backup,
and each session end after it replaces the day's end-of-day backup. A store always keeps its
newest backup, and `plastic store backup list` and `plastic store backup restore` take no daily backup, so they
find the backups as they are. Plastic runs no background process for this, and `backup.daily` is
off by default.

`plastic update` drops the `document_revisions` table of each store, and a later migration
deletes the copy the drop kept, since the table was a mistake. No setting holds these migrations
back: every store runs them, and a clean install records them as run. The update also removes the
retired setting `migrate.drop_document_revisions` from the settings rows and from `config.yml`.

## Pause

`plastic pause` sets the home-wide setting `paused`, and `plastic unpause` clears it; `plastic config get
paused` reads it, and it is false until the owner pauses. While Plastic is paused it is inactive for every agent
on the machine:

- `plastic hook start` prints only a short note that Plastic is paused, that the instructions page applies only to
  the commands that still run, one usage line for each, read from the `works_when_paused` marks of the command table,
  and that only the owner unpauses, from a terminal. It writes no session row. `hook stop`, `hook prompt`, `hook end` and `hook guard` print
  and write nothing, refuse nothing and never block the agent, so the guard does not protect the stores while
  Plastic is paused.
- One gate in every command refuses each command that is not marked `works_when_paused`, so a command added later
  refuses by default. The open commands are the reads except `console`, which Ruby can write through, `store backup`, `store backup list`, `store sync up` and `down`, `pause`, `unpause`,
  `install`, `update`, `doctor`, `config list`, `config get` and help. A refusal exits 3 and prints one line on standard error that names the command and
  says to run `plastic unpause`, with no `next:`, `because:` or step line. It writes no row, takes no backup and renews
  no claim. `plastic rollback` refuses too, because a release from before the pause ignores the setting.
- No answer that runs has a `next:` line, and `because:` names the pause, in text and in JSON.

## Chat history

`plastic hook prompt` records each prompt you type in the `chat_messages` table of
`~/.plastic/plastic.db`, with the session, the harness, the store and the intent in play. A call
with no store records the prompt with an empty store and intent. Set `chat_sync` to `full` with
`plastic config set chat_sync full` to record the reply at the end of each turn as well; the
default, `user_only`, records prompts alone.

`plastic chat list` prints the recorded messages of every store in time order, one row each with
the time, the store, the intent and the text. `--since YYYY-MM-DD` leaves out older messages; the
day starts at midnight in the zone of the clock. A message whose store folder is gone is still
listed, and one line names the store. The command only reads: the text prints to the terminal and
nothing is written. See the [page of `chat list`](../reference/commands/chat-list/README.md).

## Read the databases in a console

`plastic console` opens IRB in Plastic's own process over the databases of one store, chosen with
`--project NAME`, and the machine-wide `plastic.db`. Each file is opened read-only under the name
of its file: `work`, `knowledge`, `retrieval` and `plastic`. A write through any of them fails
with `attempt to write a readonly database`. The console is no sandbox: Ruby can still write
files. `plastic console --eval CODE`, short `-e`, runs one piece of Ruby for an agent, prints its
value and exits 0. Code that raises prints the error and exits 1. With `--json` the value prints
as JSON data, and `--json` without `--eval` exits 2. The console renews no claim and takes no
daily backup, so a call writes nothing in a store. IRB is the one of the Ruby
installation, not of the install: when the Ruby has none, the console says so and exits 1
(`gem install irb` adds it), and every other command works, `--eval` included. See the
[page of `console`](../reference/commands/console/README.md).

## Check the installation

| Command | Result |
| ------- | ------ |
| `plastic version` | Also `plastic --version`. The version, the release channel and the file the version came from. |
| `plastic doctor` | One row for each check of this harness, then one repair row. Exits 0 when every check passes and 1 on a finding. |

`plastic doctor` checks the version record, Ruby, the sqlite3 gem, the machine database, each
registered project's store and its three databases, PLASTIC.md, and each project's AGENTS.md.
In Claude Code it also checks the Claude version record, the hooks in
`~/.claude/settings.json`, the import line in `~/.claude/CLAUDE.md`, and each project's
CLAUDE.md. In Codex it checks the record in `~/.agents/plastic/VERSION`, the
hook commands and executable launchers in `~/.codex/hooks.json`, and the PLASTIC.md
line in `~/.codex/AGENTS.md`. It reports a custom `CODEX_HOME` that differs from the
installer location. Hook trust prints an unverified reminder to review `/hooks`;
that reminder does not change the exit code. A row reads `ok` or names the finding.
The repair row lists each repair once: a
command, or a line to add to a file. The doctor reads files and opens the databases read-only,
except for one repair: it rebuilds the search rows of a store that are out of step with the
passages, and prints `search index NAME: rebuilt`. A store whose evidence is gone fails with
the `plastic store backup list --project NAME` repair. The start hook never rebuilds. `--harness NAME` checks a named harness instead of the one the session row
records. When nothing names a harness, the doctor exits 2 and lists the registered harnesses.

The store checks are the databases of a store, its AGENTS.md and CLAUDE.md, its backups, its search
index and its folder layout. With `--project SLUG`, the doctor runs them on the store of that project
only, so a finding in another store does not fail it. Without `--project`, it runs them on the global
store and on every registered project's store. The checks of the installation and of the harness run
in both cases.

The doctor also gives one `layout NAME ID--SLUG:` row for each intent folder that breaks the layout,
and says what is wrong there: the files outside the layout, the retired files and an old
`revisions.md`. The retired entries of the store folder, such as `.sessions/`, get one
`layout NAME store/:` row. Each of these rows names the repair `plastic intent repair --all --project
NAME`, and the `next:` line names it too. An entry of the store folder that holds data is left to a
person: its repair says to move it out of the store folder by hand. An entry at the root of a
store, beside `store/`, that the layout does not name, such as a `REVIEWS.md` a person left there,
gets a `layout NAME ENTRY:` row whose repair says to move it out of the store by hand. The entries
the layout names there are listed in [the store folder section of the intent folder page](../help/intent-folder.md#the-store-folder). A
`revisions.md` that the repair cannot read gets the same kind of repair by hand. Each conflict that
would stop the repair, such as two files with different bytes bound for one target, gets a
`layout NAME:` row of its own. A done or abandoned intent whose folder lacks a
file that the layout requires in its state, such as `outcome.md`, gets a `layout NAME ID--SLUG:` row
that names the files and has no repair, so the doctor lists it and does not fail on it.

## Undo a migration

A migration that removes the owner's data keeps it in `legacy.db` in the store folder, in the same
transaction. A migration that removes what an agent made by mistake deletes it and keeps no copy and offers no undo. The ledger in `plastic.db` records each migration that runs on a
store. Every migration runs for every store, with no switch, including the one that drops
`document_revisions` and the one that trims what it kept in `legacy.db`.

| Command | What it does |
| ------- | ------------ |
| `plastic store migration list --project SLUG` | Prints the newest version the store records, the rows its `legacy.db` holds, its ledger rows and what a down would undo now. The store answers for itself, and the ledger rows are its history. It changes nothing and offers no next command. |
| `plastic store migration down --project SLUG` | Backs the store up and puts back the rows the newest migration kept, in their old shape, then offers `plastic store migration list --project SLUG`. |
| `plastic store migration purge VERSION --project SLUG` | Takes a backup of the store when the newest is older than 12 hours, as other commands that can lose data do. Then it removes the rows one migration kept and gives their space back to the disk. After it, a down cannot undo that migration. |

A down exits 3 and changes nothing when the store is not at the newest version, when the newest
migration the store records kept nothing or its rows were purged, or when a row it would put back changed after
the migration. `plastic update` migrates the store up again after a down.

## Commands write the intent folder

Commands write every core file of an intent folder. `plastic intent new` writes `intent.md`,
`plastic intent spec ID --from FILE` writes `spec.md`, and `plastic intent outcome ID --from FILE`
and `plastic intent note` write `outcome.md`. The other core files are printed from the rows.
`plastic intent abandon ID` refuses with exit 1 until outcome.md holds its summary and an
`Abandoned` line, and names the command that writes each. A started intent also needs its
`Reverted` line first.

A command that prints an intent's files refuses with exit 1, before it writes a row, when one of
those files changed by hand since its last print, and offers `plastic store sync up` to read it
first. A core file on disk that no row holds counts as changed by hand too, so a hand-written
`outcome.md` that no sync has read is never built again from empty rows and overwritten.

With `sync.keep_resources_edits` on, a file under `resources/` is left out of that check. An agent
may edit a report it recorded, or another file under `resources/` that a sync read, and the next
command goes on. The command does not print over the edited file, and the rows keep their last copy
until `plastic store sync up`, `plastic intent report` of that report or the result read of `plastic
node done` reads the new bytes. The core files, `graph.json`, `work.log`, `context.json` and
`store/index.json` keep the check. The setting is off by default.

With `store.keeps` set to `database_only` (the default is `database_and_disk`), a command writes rows and prints no core file, no row joins `printed`, and `plastic store sync down` exits 0 with the line that nothing is printed. Any other value is refused with exit 2. `plastic store folders import` takes the folders of done and abandoned intents into the databases: every file becomes rows (text as documents, binary, scratch and reference files whole into `sqlar` with their sha256), the bytes of every file are checked against the rows, and only then are the files and the empty folders removed. A file with no row, or with other bytes than its row, stops the call with exit 3, lists the file and removes nothing in that store. An open intent keeps its folder. `--dry-run` shows the counts and changes nothing, a real run takes a backup first, and a second run reads and removes nothing. With `database_only`, `plastic intent end` and `plastic intent abandon` import, check and remove the folder of that intent. The import writes no sync setting.

`plastic store sync up` fails with exit 1 on a hand edit of the `spec.md` or the `outcome.md` of a
done or abandoned intent, and offers `plastic store sync down --overwrite PATH` to print the file
from its rows again. A link that `plastic intent repair` rewrote in such a file, with its
`amended` line on the work log, still syncs.

The guard hook, `plastic hook guard`, runs before each tool call that can write in Claude Code
and Codex. It denies the call, with a reason that names the command to run, when the call writes:

- a core file of a store, such as `spec.md`, `store/index.json` or a database
- any file of a done or abandoned intent
- a file in an intent folder that no intent owns, such as a folder made by hand
- an intent record under `docs/plans/` or `docs/specs/` in the project tree

It reads the path of a file tool, the files of a patch, and the write forms of a shell command.
It reads a command line as the shell does: words, quotes, operators, redirections, here-documents
and command substitutions, so a `cd` word, a `>` or `;` inside quotes, or the body of a
here-document given to `cat` names no path. The write forms of a shell command are:

- an output redirection, such as `>`, `>>`, `>|` or `&>`
- the files of `rm`, `mv`, `cp`, `tee`, `touch`, `mkdir`, `chmod` and `dd of=`
- both paths of `ln`, the link and the path it links to
- an editor, such as `vi`, `vim`, `nano`, `emacs` or `ed`
- an edit in place by `sed -i`, `perl -i` or `ruby -i`
- a script that shows a write call

A script is the code an interpreter such as `ruby`, `python3`, `node`, `perl` or `awk` is given
with `-e`, `-c` or `--eval`, on standard input, in a here-document or through a pipe. It writes only
when its text shows a write call, such as `File.write`, `open` with a write mode, `FileUtils`,
`os.remove`, `fs.writeFile`, `system` or backticks. Then these count as written: the paths in its
text, also inside `%q(...)` or `%w[...]`, the values of the variables it names, such as `F` in
`F=spec.md ruby -e 'File.write(ENV["F"], 1)'`, and the command's own arguments.

These are read as commands of their own: a script given to a shell such as `sh`, `bash`, `zsh`,
`dash`, `ksh`, `fish` or `tcsh`, the command after a wrapper such as `sudo`, `env`, `timeout`,
`nice`, `xargs` or `busybox`, each command that `find -exec` runs, the command that `ssh` sends,
and a command substitution, also one inside `${...}`, `$((...))` or the body of a here-document
whose word is not quoted. A shell takes its script the way the shell itself does:

- With `-c`, also after other flags or `--`, the first word after the options is the script, and
  the words after it are `$0` and on.
- With `-s`, or with no word after the options, the script comes on standard input, and the words
  after the options are `$1` and on.
- Otherwise the first word after the options is a program file, which the guard does not read,
  unless it is `/dev/stdin`.

Standard input is the body of a here-document, a here-string, or the text that `echo`, `printf`
or `cat` with a here-document pipes into the command. A command substitution whose commands are
only `echo`, `printf` or `cat` with a here-document shows what it prints, so that text is read in
its place. The words of `eval`, and the standard input of `source` or `.`, are read as commands of
the shell itself. A variable that the line assigns earlier is expanded, the default value in
`${NAME:-value}` is read when the line does not assign `NAME`, and a glob is read against the files
on disk. A command whose name holds a variable or a substitution that the line does not show may be
any command, so each of its arguments counts as written. A relative path is read from the folder
that the `cd` words before it move to, and a `cd` inside a subshell, `( ... )`, ends with it. A
read, such as `cat`, `grep`, `sed -n` or a script with no write call, passes. Only the `resources/`
folder of an open intent, and any file under it, is open to the agent. The guard is on for every
install and has no setting.

The guard also denies a command that runs a script made from output it cannot see, whatever the
command names, because that script may write any file. Such output comes from a command
substitution that runs any other command, as in `eval "$(ssh-agent -s)"` or
`bash -c "$(cat tool.sh)"`, and from a process substitution, as in `bash <(curl -s URL)` or
`source <(tool)`. Run the command inside the substitution on its own first, then pass the script
as text. The same holds for a script that holds an escape the guard does not decode: a `$'...'` text,
or `echo` or `printf` text, with a backslash in it, given to a shell, `eval` or an interpreter. The
value of an alias is read as a script when the alias is defined.

The guard reads the words of a command and runs nothing, so it cannot see:

- what a program file opens, such as `ruby tool.rb` or `bin/build`
- a path held in a variable that the line does not assign, other than `HOME` and `PLASTIC_HOME`, or
  built by the shell at run time
- a relative path after a `cd` to such a variable, `cd -` or `popd`
- a write by a command that another command starts from text it reads at run time, such as `xargs`
  with its paths on standard input, or `make`
- which argument a script that writes only reads: a core file given to it counts as written, so copy
  the file to `resources/` first

## The resources layout

An intent folder keeps its notes in the root and its other files under `resources/`:
`resources/output/reports/` for the recorded reports and the reports the config makes
mandatory, `resources/output/files/` for every other output, `resources/references/` for copies
of outside material, and `resources/tmp/` for tool output, packets, plans, notes and other state
that no sync keeps. A sync reads the output folders by file type: Markdown and HTML by default, and
more types through the setting `sync.types`. In `resources/output/reports/` it reads only a
report that `plastic intent report ID PATH` recorded or that the setting `reports.mandatory`
names; every other file there stays on disk with no row. Which work needs a report is the
guidance of `plastic help completion-and-done`; the command records. Each recorded report gets
one line under `## Reports` in outcome.md. PATH is the path inside the intent folder, or the
absolute path of the file: the command cuts the intent folder from an absolute path, as the store
names the folder or with its links resolved, and stores and prints the same path a relative
argument gives. An absolute path outside the intent folder exits 1 and says so. The intent folder
itself, with or without a closing slash, exits 1 and says it is the intent folder itself. A double
slash right after the folder exits 1 too. Each refusal names the path as given.
`plastic intent unreport` takes PATH the same way, with `--dry-run` too, and answers that the
intent folder is no recorded report. `plastic intent unreport ID PATH --reason TEXT` removes a
report recorded by mistake: it drops the rows of the report, takes its line out of `## Reports`,
and deletes the file, or moves it to `resources/tmp/` with `--to-tmp`. The work log keeps the
`reported` line and gains a `removed` line with the reason, so the sync, the repair and the doctor
no longer count the report. On a done or abandoned intent the removal also writes an `amended`
line for the changed outcome, as a repair does, and `--dry-run` previews the removal. When a sync
up no longer reads a path, it removes the rows of that path. `resources/references/` is read only when its
setting is on, and `resources/tmp/` never. When a sync finds a type it does not read, it says
so in one line and records the type once in `sync.asked`.

`plastic intent repair ID` applies this layout to the folder of one intent, and `plastic intent
repair --all` applies it to every intent folder of the store and to the store folder. It renames
a file that has an older name, and moves each other file to the folder the layout names. It moves
the rows with the files, rewrites the relative links that point at a moved file, and runs a sync
up. A link that named no file before the move is left as it is. A loose Markdown or HTML file moves
to `resources/tmp/`, and a file directly under `resources/output/` of another type moves to
`files/`. A links file, whose name ends in `links.md` and which lists where the reports were
published, moves from `resources/` or `resources/output/` to `resources/output/reports/`. A file in
`resources/output/reports/` that is neither recorded nor mandatory is named and moved to
`resources/tmp/`, unless it is a links file at the root or lies in the subfolder that holds a
recorded or mandatory report. That subfolder keeps the parts of its report, such as the build
script, figures and published copy. The root of the reports folder is no report's subfolder, so a
report with parts gets a subfolder of its own. A file that a recorded or mandatory report of any
intent links to stays where it is. The repair removes the retired files that the layout names, such
as an old lock. It turns each entry of an old `revisions.md` into an `amended` line with the date
of the entry, then removes the file. With `--all`, it also removes the retired entries of the store
folder, such as `.sessions/` and `.tmp/`, and names each entry that holds data and leaves it.

A done or abandoned intent keeps its work. The repair changes its structure, and inside its files
it changes only a relative link that points at a file the repair moved. Its folder gets one
`amended` line on the intent's work log that lists every rename, move and removal, each kind with
its reason. The files of an old `actions/` folder move as one change, and an empty `.gitkeep`
placeholder is removed, not moved. A link the repair rewrites, in a done intent as in an open one,
is an amendment of its own: it gets an `amended` line whose row keeps the exact old and new link in
the fields `old_text` and `new_text`. An intent that
a driver claim or a live node claim holds is refused with exit 3, and `--all` repairs the other
intents first. Both the run and `--dry-run` print one line for each intent folder, the links that
change, the other `amended` lines and the totals: the intent folders and their changes by kind,
counted apart, the links that change, the `amended` lines and the links left as they are. The run
prints its totals first and `--dry-run` prints them last. The links left as they are print only as
a count unless `--links-left` lists each one. `--dry-run` writes nothing. A target that holds other
bytes than the file that would move onto it stops the call with exit 3 and names the
target. Two or more files with different bytes that would move to one target stop the call too,
such as `resources/a.md` and `resources/output/a.md`, which both belong in `resources/tmp/a.md`.
The refusal names the target and each file, and it names every such conflict of the call, one per
line, before anything changes. Files with the same bytes that would move to one target leave one
copy there. The repair moves one of them and removes the others with their rows, as it removes a
file whose target already holds its bytes, and the links to each of them point at the target.
Targets that a Mac's default disk holds as one file are one target on every disk: targets that
differ only in letter case, such as `resources/tmp/A.md` and `resources/tmp/a.md`, the NFC and NFD
spellings of one name, such as `café.md` with an accented `é` or with an `e` and a separate accent,
names with combining marks in another order, such as a `J` with a dot below and a caron, and names that
differ only under Unicode's full case rules, such as a capital and a final sigma, or `SS` and `ß`. The repair spells such a target as the file already there or as the first of them. A
path whose bytes are not valid UTF-8 matches only the same bytes. An empty `.gitkeep` is never part
of such a conflict, since the repair removes it.
Each done or abandoned intent whose folder lacks a file that the layout requires in its state, such
as `outcome.md`, gets one `missing` line in the run and in `--dry-run`. The repair lists it only
and writes no such file, since the work of a closed intent is not written again. A second run
changes nothing: it says `repaired: nothing to change`, or lists the missing files again.

## Help that costs nothing

`plastic help` reads one table and loads no command file. It prints the core commands first,
then one heading for each family: intent, project, sync, session, config, backup, migration,
document, architecture, node, edge, graph, chat and hook. `plastic help FAMILY` lists one family, and
`plastic help --json` prints a list of families, each with its commands. `plastic <command> --help` prints
the usage line without building the command. An unknown command prints the closest name.

## Exit codes

| Code | Meaning |
| ---- | ------- |
| 0 | Succeeded |
| 1 | Failed |
| 2 | Called wrongly |
| 3 | Refused. The line under the refusal says whether the step belongs to the owner or to the agent |

## Starts without Node

`exe/plastic` is a Ruby script. It uses the Ruby standard library only and loads with
RubyGems off. `install.sh` installs it from a GitHub release. In an installed release,
`bin/plastic` is a shell launcher that starts the release's own Ruby by its full path, so the
Ruby on your `PATH` does not matter.
