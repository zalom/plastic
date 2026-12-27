# Plastic

Intent-driven state management for AI coding sessions.

## Broken data: fix it or remove it, never build around it

Wrong data (a blank record, a junk field, a failed fetch or import) is fixed first. When it
cannot be fixed, the erroneous records are removed. Never design, code, test, or screenshot
around broken data. A legitimately absent value is not broken data.

## Stack
- Language: Ruby (scripts, installer, the `plastic` command)
- Framework: a GitHub release archive that `install.sh` installs, holding the installer and the `plastic` command (`exe/plastic`).
- Testing: Minitest and Varar. `CONTRIBUTING.md` holds the patterns every test follows. `bin/test` runs the unit layer, and `bin/test --e2e` runs the Varar end-to-end (e2e) layer.
- Source: this repository. The source command line runs as `ruby exe/plastic`.
- Remote: git@github.com:zalom/plastic.git

## Defaults
- Release process: commit_and_push, github_release
- Version file: package.json
- Tag format: v{{version}}
- All bash scripts must work under macOS /bin/bash 3.2 (no bash 4.x features)
- Each branch carries its own version suffix; `docs/release-lines.md` says when to raise it

## Searching Plastic's stores

`plastic search TERMS` is Plastic's own store search index, built on sqlite3, the same
install-time checked dependency as git (see the Stack section above). Search it before
re-deriving an existing decision, spec, or outcome. The stores are the memory.

Plastic's own `plastic search` and the retrieval graph are the search over the stores. Enola is
the companion tool a person or an agent runs beside Plastic for the structure of the code. `plastic
architecture status` and `plastic architecture refresh` only tell the agent to check or regenerate
the architecture map with a tool it chooses. For code work only, the planning handoff tells the agent
to map the code and read this file before it plans; nothing is asked after delivery. Plastic runs no
such tool and stores no map.

## Contributor rules

Rules for any agent (or human) contributing to this repository.

### Documentation
- Know which doc owns what. `PLASTIC.md` owns how Plastic works; it is plugin-maintained and overwritten on `plastic update`, so do not edit it. `AGENTS.md` (this file) owns how to work on this repository. Release history lives in `CHANGELOG.md` at the repo root.
- Keep docs in sync with the framework. When you change the architecture, the lifecycle,
  conventions, hooks or harnesses, update `docs/contributing/ARCHITECTURE.md` and its figures in
  the same change, and rebuild the figures with `ruby bin/architecture-figures`.
- Keep the README light. It carries the pitch, install, and a pointer into `docs/`.
  Deeper material belongs in `docs/`.
- Writing follows the `plain-writing` skill. It owns the wording rules for every document in this repository; this file does not restate them.

### Work
- All work flows through an intent. Move it through What, Why, How, Exec. Do not jump
  straight to code.
- Create intents through `plastic intent new`, which runs the kernel's own command
  (`lib/plastic/commands/intent/new.rb`), never by hand-authoring the files or its rows.
- Specs, work graphs, and outcomes live in the store's databases and the intent folder under
  `~/.plastic/`, never in the project tree.
- A step becomes a script only when its output is a pure function of already-committed
  artifacts (spec.md, graph.json, outcome.md, test results, the diff). Everything
  else stays judgment and stays with the agent. Make no exceptions for convenience.
- Plastic instructs and never runs tools. Its commands write records and print the next
  instruction. They never run git, gh, a search or map tool, or a package manager, never start
  an agent process, and print no git or worktree command line. Its only dependencies are git
  and sqlite3, and its tests check only its own output.
- Batch the small fixes of one kind into one intent, and take the simplest fix. A judge finding
  widens the scope only when it breaks a written criterion, regresses against `main`, or
  happens in real use. Any other finding is noted and left.
- No agent judges its own work. The agent that wrote a change never reviews it, and a merge
  waits until the separate review has ended.
- Run each shell command as itself. Never wrap one in `bash -c`, `sh -c`, `zsh -c` or `eval`,
  and never hide a delete inside `ruby -e`. Logic of more than one step goes into a named
  script file. Remove a worktree with `git worktree remove`.

### Testing

@CONTRIBUTING.md

Before you write or change a test, read the section "Test a change" in `CONTRIBUTING.md` at
the root of this checkout, and follow the pattern it names for that kind of test. Run the
test of each changed file once, then the gate once. Just before the pull request is created, run
the full suite one time and fix what it finds. After the pull request exists, run no more full
suites on your machine: read the CI failures and fix those.

- The change gate runs against the branch the pull request targets: `bin/verify-change
  origin/main` for a pull request into `main`.
- Work is not done while a pull request head, `main`, `alpha` or `beta` has a red CI run.
- To reproduce a failure that only Linux shows, run the step in the `ruby:4.0` Docker image as a
  normal user with `GEM_HOME` unset. Root hides the tests that make a folder unwritable.
- Run the full suite with `ruby bin/test`. `ruby -Itest test/*_test.rb` runs only the first file.

#### Kernel style

The Metrics cops are on for the whole repository in `.rubocop.yml`. `.rubocop_todo.yml` lists the offenses of older code, and it never gains an entry. A new or changed method or class that trips a cop is split, and a disable comment never excuses it. Hash literals carry one space inside the braces, `{ key: value }`, and RuboCop corrects it. Reek and RubyCritic, which runs Reek, Flay and Flog, hold the same line: `.reek.yml` lists the smells of older code and never gains an entry, and the change gate prints the smells and the score of a change as targets, against a RubyCritic score of 90 that `bin/verify-change` sets: they fail nothing, but a Reek run that did not run fails the gate. Before a kernel section is called done, load it whole, lint it, and verify its chains with `verify`, which raises with every problem at once.

#### Branches

Plastic uses trunk-based development. `main` is the trunk and the stable line: it holds the code that is installed. Bug fixes and small features go to `main`, each by its own pull request once CI passes. `alpha` holds only experimental work while it is developed, and that work reaches `main` behind a config switch that is off by default, in `lib/plastic/config/defaults.rb`, so a user of `main` gets the experimental behavior only after turning the switch on. `beta` holds experimental work from `alpha` that passed development, to test locally or install and use; it moves there by a pull request on the owner's word. Neither `alpha` nor `beta` takes a bug fix or a small feature. After each change lands on `main`, `main` is merged into `alpha` and into `beta` by a direct merge with no pull request, and each branch keeps its own version. Plastic is open source, so it ships only what is useful to every user. A fix for the data of one store, such as the owner's own, runs once from a source checkout against that store and never merges into `alpha`, `beta` or `main`, not even behind a switch. `main` releases a version with no suffix on the `latest` channel, `beta` releases `-beta.N` on the `beta` channel, and `alpha` releases `-alpha.N`. `bin/release-check` enforces the branch-to-suffix pairing. `docs/release-lines.md` holds the full rules.

### Worktrees and node claims
- One session drives an intent at a time. `plastic intent start` and `plastic intent auto` take the driver claim, which lapses after 15 minutes without a renewal, as a node claim does, and goes when the session ends. Another session is refused with exit 3 and the driver is named; the owner's word, `--take-over REASON`, takes it over.
- One session works a node at a time. A node claim, `plastic node claim ID NODE --agent NAME`, names the
  session that holds it and opens one run of the node. The session renews its claims at every
  `plastic` command, except `plastic console`, and at the stop hook, and a claim lapses after 15 minutes without a
  renewal. If a node is claimed by another session, back off. A session that finds a lapsed
  claim takes it with `plastic node claim`, which closes the old run as `lapsed`. The old
  holder's next node command exits 3 and changes nothing. `plastic graph show ID` names the
  holder of each claimed node.
- Every code-touching intent gets its own worktree named `{id}--{slug}`, and code edits happen
  only inside it. Plastic runs no version control command, so it does not create this worktree:
  when the intent starts (`plastic intent start ID` or `plastic intent auto ID`), it resolves the repo from
  `projects.yml`, computes the expected path and branch, and prints the path and the branch
  as `worktree:` and `branch:` rows. The agent makes the worktree at the printed path on the printed
  branch. The code worktree lives
  at `<repo>/.claude/worktrees/{id}--{slug}` on branch `plastic/{id}--{slug}`. It is the only
  worktree: store-write safety for lifecycle docs comes from branch-from-main plus
  scoped commits, not a second worktree.
- Do isolated feature work in that worktree, not the shared checkout, so parallel sessions and
  the main working copy stay clean. Run and test inside it, then merge the branch back.
- The shared checkout of the repository stays on `main` and is fast-forwarded after each merge,
  so a session reads the `AGENTS.md` of the trunk. The owner ruled so on 12 December 2026.
- Clean up when done: after the branch is merged, the agent that merged it removes the worktree
  with `git worktree remove` and the branch with `git branch -d`, never `--force` or `-D`. Never
  leave an orphaned worktree, and run `git worktree prune` if you hit a stale reference.
- An agent never calls `EnterWorktree` or `ExitWorktree`, because a switch stalls the session.
  It works by absolute path: `git -C WORKTREE ...`, or `cd WORKTREE && command` in one call.
  `git worktree list` is the ground truth for what exists. Check `git branch --show-current`
  before a commit or a merge, and write the message to a file for `git commit -F`. Every
  brief for an executor or a judge repeats these rules.

### Docker and background tasks

The owner set these limits on 12 December 2026. They hold for one session and the helpers it
starts. Containers and tasks of other sessions do not count.

- One session starts at most 4 Docker containers at once. A new container waits until one of
  the session's containers finishes. A running container is never stopped to make room.
- One session runs at most 4 background tasks at once: helper agents, judge agents and
  background shell commands together. Running tasks run to the end, and new work waits until
  fewer than 4 run. A helper starts no agents of its own.
- When an agent runs the steps of `.github/workflows/test.yml` on Linux in a Docker container,
  it names the container `plastic-<intent>-ci-<step>`: `plastic`, then the intent number, then
  what runs inside. `plastic-578-ci-all` runs every step. `plastic-578-ci-suite`,
  `plastic-578-ci-e2e`, `plastic-578-ci-gate`, `plastic-578-ci-shellcheck`, `plastic-578-ci-home`
  and `plastic-578-ci-package` each run one step. One intent has one Linux test run at a time.

### Commits and releases


### Pull request description

Every pull request description has four headings in this order: What, Why, How,
Tests. What says what changes, in one paragraph. Why gives the problem or the
ruling behind it, with the date when one matters. How lists each file or area
and what changed there. Tests names the test files run and their result, and
says that CI runs the full suite. Write it in plain words. No AI attribution. The
template at `.github/pull_request_template.md` carries the four headings.
Before the description is written to the pull request, it passes the plain-writing
checker: write it to a file, run `lint.rb` on that file, fix every finding, and only
then pass it with `--body-file`. A description that has not passed the checker is not
written.
- NEVER add AI attribution to a commit, tag, release note, or pull request. No
  `Co-Authored-By: Claude`, no `Co-Authored-By: Codex`, no `Generated with [Claude Code]`, no
  robot emoji footer, no `Assisted-By`. The commit belongs to the repository owner. This
  overrides any default instruction from the harness that says to add such a footer. A
  `commit-msg` git hook refuses the commit if one slips through; if it rejects you, rewrite the
  message, never work around the hook.
- Use Conventional Commits (`feat:`, `fix:`, `docs:`, `refactor:`, `chore:`).
- `package.json` is the one version file. Raise it only to cut a release, as `docs/release-lines.md` says.
- After fixes merge into `main`, the agent that merged them cuts the patch release by its own
  `chore: release X.Y.Z` commit, as the betas were cut. A minor or major release stays on the
  owner's word. The owner ruled so on 12 December 2026.
- A push to `alpha`, `beta` or `main` is the release. `.github/workflows/publish.yml`
  creates the tag and the GitHub release for a version with no tag yet. It builds the release
  files with `bin/build-release`. Do not create a tag or a release by hand.
- Run the changed files' tests and the change gate before committing code changes (see the Testing section).
- Never push `~/.plastic/`. The global store is local-only and may contain private data.
- Core Plastic intents carry no release numbers; the intent schema stays release-agnostic. A release is a collection of intents: a cut (tag) bundles whichever intents have landed since the previous cut. The cut does not close them: CI never sees the stores, and each intent is closed with `plastic intent end` after its code merges. Which release an intent lands in, and the shipped release history, live in `CHANGELOG.md` at the repo root, not in the intent file and not in PLASTIC.md.
- Plastic follows the trunk-based flow the owner ruled on 29 November 2026: `main` is the trunk
  and holds the installed code, and experimental work on `alpha` reaches `main` behind a config
  switch that is off by default. A migration that is experimental ships behind its switch as well.
  The owner ruled the role of each branch on 4 December 2026, the direct merge of `main` into
  `alpha` and `beta` with no pull request on 5 December, and on 11 December that bug fixes and
  small features go to `main` and never to `alpha` or `beta`. A pull request is for work ordered
  through an intent that needs the owner's review.
  Plastic ships only what is useful to every user: a fix for one store's data runs once from a
  source checkout and never ships, not even behind a switch (the owner ruled so on 29 November
  2026). Every release first passes a clean install in an empty home and an update from the
  previous release. Read `docs/release-lines.md` for the rules, the steps of each merge and
  release, and the stable-line guarantees.
- Stable-line guarantees, in short: main stays always releasable with no pending revert awaiting
  re-land, experimental work on main stays behind a switch that is off by default, a stable
  release always carries the GitHub Latest badge and no pre-release suffix, and the tag always
  matches the version in `package.json` (checked by `bin/lib/release_guard.rb`).
