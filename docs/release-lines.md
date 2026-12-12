# Release lines and channels

Plastic uses trunk-based development. `main` is the trunk and the stable line: it holds the code
that is installed, and bug fixes and small features land on it. `alpha` holds only experimental
work while it is developed, and that work reaches `main` behind a config switch that is off by
default, so `main` stays releasable while the work is tried. `beta` holds experimental work from
`alpha` that passed development, to test locally or install and use. Neither `alpha` nor `beta`
takes a bug fix or a small feature. After each change lands on `main`, `main` is merged into
`alpha` and into `beta` by a direct merge with no pull request.

The owner ruled the trunk and the switch on 29 November 2026, the role of each branch on 4
December, the direct merge on 5 December, the place of bug fixes and small features on 11
December, and on 12 December 2026 who cuts a release and where the shared checkout stays.

A push to `alpha`, `beta`, or `main` is the release: `.github/workflows/publish.yml` creates
the tag and the GitHub release for a version that has no tag yet. A push whose version already
has a tag publishes nothing. `install.sh` and `plastic update` install from those releases.

| Branch | Channel | Version | What it holds |
| --- | --- | --- | --- |
| `main` | `latest` | no suffix | The trunk and the stable line: the installed code. Bug fixes and small features land here, and experimental work sits behind a switch that is off by default. |
| `alpha` | `alpha` | `-alpha.N` | Experimental work while it is developed. |
| `beta` | `beta` | `-beta.N` | Experimental work from `alpha` that passed development, to test locally or install and use. |

`bin/release-check` enforces the branch-to-suffix pairing. The test workflow runs the suite on
every push to the three branches and on every pull request into them, so a direct merge into
`alpha` or `beta` gets its suite run from the push.

## The rules

1. **Work lands by a pull request.** A change lands on its branch once CI passes. The one
   exception is the merge of `main` into `alpha` and `beta` in rule 7, which is a direct merge.
2. **`main` is the trunk.** A bug fix, a small feature or a finished change goes to `main`, and
   `main` is always releasable.
3. **Experimental work starts on `alpha`.** It reaches `main` from `alpha` behind a config switch
   in `lib/plastic/config/defaults.rb` that is off by default, with tests for the switch on and
   off. A user of `main` gets the experimental behavior only after turning the switch on. A
   migration that is experimental ships behind its switch as well.
4. **`beta` is for testing.** Experimental work that passed development moves from `alpha` to
   `beta` by a pull request on the owner's word, to test locally or install and use. `beta` takes
   no bug fix and no small feature.
5. **What ships is useful to every user.** Plastic is open source. A fix for the data of one
   store, such as the owner's own, runs once from a source checkout against that store and never
   merges into `alpha`, `beta` or `main`, not even behind a switch. The owner ruled so on 29
   November 2026.
6. **The owner turns a switch on by default.** Once the owner makes the work the default, the
   default turns on, and a later change removes the switch and the old path.
7. **`alpha` and `beta` follow `main`.** After each change lands on `main`, `main` is merged into
   `alpha` and into `beta` by a direct merge with no pull request, so both stay mergeable from
   `main`. Each branch keeps its own version.
8. **The agent that merged fixes cuts the patch release.** After fixes merge into `main`, the
   agent that merged them cuts the patch release by its own `chore: release X.Y.Z` commit, as
   the betas were cut. A minor or major release stays on the owner's word. Raising the version
   in `package.json` on a branch is what publishes a release from it.
9. **A branch moves only by a merge or a fast-forward.** No branch is force-pushed, and a pushed
   branch is never rebased.
10. **The shared checkout stays on `main`.** The shared checkout of the repository stays on
    `main` and is fast-forwarded after each merge, so a session reads the `AGENTS.md` of the
    trunk. Work on any other branch runs in a worktree.
11. **A change to what ships adds its changelog line.** A pull request that changes a file the
    release ships adds one line under `## Unreleased` in `CHANGELOG.md`, so the release lists
    every change that merged. `bin/changelog-check` refuses the pull request in CI when the line
    is missing, and nothing skips the check. A release cut changes no shipped file, so it passes.
    The merge of `main` into `alpha` and `beta` is a push, where the check does not run.
    [Add a changelog line](../CONTRIBUTING.md#add-a-changelog-line) says which files ship.

A clean install and an update from the previous release prove each release, as the section
[Prove a release before the push](#prove-a-release-before-the-push) says.

## Merge main into alpha and beta

After each change lands on `main`, merge `main` into `alpha` and into `beta` directly, with no pull
request. Each branch keeps its own version in `package.json`, so the merge never fast-forwards,
and the version that `main` brings is set back. The shared checkout stays on `main`, so the merge
runs in a worktree of the branch. For `alpha`:

```bash
git fetch origin
git worktree add /path/to/scratch/alpha alpha && cd /path/to/scratch/alpha
git pull --ff-only origin alpha
git merge --no-ff --no-commit origin/main
```

When the merge stops on `package.json` or changes the version in it, set the version back to the
one `alpha` carried. In `CHANGELOG.md`, keep the lines of both sides. Then check the version,
commit and push:

```bash
ruby bin/release-check --branch alpha
git commit -m "chore: merge main into alpha"
git push origin alpha
```

`ruby bin/release-check --branch alpha` must pass before the push: it checks that the branch
carries a version of its own channel. That version already has its tag, so the push publishes
nothing, and the test workflow runs the suite on the result. Remove the worktree with
`git worktree remove /path/to/scratch/alpha`, then do the same for `beta`.

## Move tested work from alpha to beta

On the owner's word, experimental work on `alpha` that passed development moves to `beta` by a
pull request, so CI runs the suite on the result and the owner reviews the move.

1. Merge `main` into `beta` first, as the section above says.
2. Branch from `beta` and merge `alpha` into that branch, keeping the version of `beta`. The
   merge brings all of `alpha`, so move the work only when everything on `alpha` passed
   development.
3. Open a pull request into `beta` and merge it once CI passes. The version on `beta` already
   has its tag, so the push publishes nothing. A beta release, as described below, lets the work
   be installed through the `beta` channel.

## Bring experimental work from alpha to main

1. On `alpha`, put each piece of experimental work behind a switch that is off by default, with
   tests for both values. If work that only one store needs has reached `alpha`, remove it first,
   as rule 5 says. The merge in the next step brings all of `alpha`, so no piece may be left
   without its switch.
2. Branch from `main` and merge `alpha` into that branch, keeping the version of `main`.
3. Open a pull request into `main` and merge it once CI passes. The version on `main` already
   has its tag, so the push publishes nothing.
4. Merge `main` into `alpha` and into `beta`, as
   [Merge main into alpha and beta](#merge-main-into-alpha-and-beta) says.

## Release main

1. Branch from `main`. After fixes merge into `main`, the agent that merged them does this for
   the next patch version; a minor or major release waits for the owner's word. Move the entries
   under `## Unreleased` in `CHANGELOG.md` to a heading for the new version, set `package.json`
   to that version with no suffix, and commit `chore: release X.Y.Z`.
2. Prove the release with the two installs of the next section.
3. Open a pull request into `main` and merge it once CI passes. The push to `main` publishes the
   release.
4. Fast-forward the shared checkout to `main`, then merge `main` into `alpha` and into `beta`,
   as [Merge main into alpha and beta](#merge-main-into-alpha-and-beta) says. Each branch keeps
   its own version.

## Release a beta

A beta release lets the work on `beta` be installed through the `beta` channel.

1. On the owner's word, branch from `beta`, set `package.json` to the next `-beta.N` version, and
   commit `chore: release X.Y.Z-beta.N`.
2. Prove the release with the two installs of the next section.
3. Open a pull request into `beta` and merge it once CI passes. The push to `beta` publishes the
   beta.

Raise the version on `alpha` when an alpha release is wanted: the push that carries it publishes
it.

## Prove a release before the push

Every beta and every stable release passes two installs in a throwaway home before the push that
publishes it: a clean install in an empty home, and an update from the previous release with that
release's own installer. Both must pass.

Set each variable from a literal path, never from `$HOME` in the same line. Build the release
files from the release branch first:

```bash
V=X.Y.Z-beta.N; R=/path/to/scratch/release
ruby bin/build-release --version "$V" --directory "$R"
```

### The clean install

The clean install runs every migration from nothing, as a new user's first install does. Install
the build in an empty home, then start Plastic in it:

```bash
S=/path/to/scratch/clean; mkdir -p "$S/boot" "$S/.claude"
tar -xzf "$R/plastic.tgz" -C "$S/boot" package/scripts package/lib
ruby --disable-gems "$S/boot/package/scripts/install-release" --directory "$R" --version "$V" \
  --home "$S/share" --bin "$S/bin" --plastic-home "$S/.plastic" --user-home "$S"
export HOME=$S PLASTIC_HOME=$S/.plastic
"$S/bin/plastic" init a
"$S/bin/plastic" version
"$S/bin/plastic" status
```

`plastic version` must name the new version, and each command must exit 0.

### The update from the previous release

`plastic update` runs the installer of the release already installed, not that of the new one.
So the update proof installs the previous release first and updates it with its own
`scripts/install-release`, the line that `plastic update` prints. Download the previous release,
install it as the clean install does, and give it some work:

```bash
P=/path/to/scratch/previous; U=/path/to/scratch/update; OLD=X.Y.Z-beta.M
gh release download "v$OLD" --dir "$P"
mkdir -p "$U/boot" "$U/.claude" "$U/demo"
tar -xzf "$P/plastic.tgz" -C "$U/boot" package/scripts package/lib
ruby --disable-gems "$U/boot/package/scripts/install-release" --directory "$P" --version "$OLD" \
  --home "$U/share" --bin "$U/bin" --plastic-home "$U/.plastic" --user-home "$U"
export HOME=$U PLASTIC_HOME=$U/.plastic
"$U/bin/plastic" init a
"$U/bin/plastic" project new demo "$U/demo"
"$U/bin/plastic" intent new "A first intent" --project demo
```

Then update it to the build with the installer of the previous release, and read the work back:

```bash
ruby --disable-gems -rrbconfig "$U/share/active/scripts/install-release" --directory "$R" \
  --version "$V" --home "$U/share" --bin "$U/bin" --plastic-home "$U/.plastic" --user-home "$U"
"$U/bin/plastic" version
"$U/bin/plastic" status --project demo
```

`plastic version` must name the new version, and `plastic status` must show the intent.

## Follow a pre-release channel

`install.sh` installs the stable release only. To follow a beta or an alpha release, install the
stable release, then name the channel:

```bash
plastic update --channel beta
plastic update --channel alpha
plastic update --channel stable   # Back to the stable channel
```

`plastic update` keeps the release it replaces, so `plastic rollback` can return to it. Without
`--channel`, an update stays on the channel of the active release. `plastic version` prints the
channel.

A store that a run of unreleased code has moved past every release is newer than the installed
code, and every command but `plastic update` refuses it with exit 3. `plastic update` and
`plastic update --dry-run` still run: they leave the store as it is, and an update installs the
newest release of the channel. When no release is newer, `plastic update` and its dry run exit 1
and say the store came from unreleased code; wait for a release that holds its migration.

## Stable-line guarantees

What a user on the `latest` channel can rely on:

1. `main` is always green and releasable. No pending revert awaiting re-land sits on `main`.
2. A stable release carries no pre-release suffix, releases on the `latest` channel, and the
   newest stable release always carries the GitHub "Latest" badge.
3. The release tag always matches the version in `package.json`. `bin/lib/release_guard.rb`
   checks it.
4. Experimental work on `main` stays behind a switch that is off by default, so a stable
   release gives a user the experimental behavior only after the user turns the switch on.
5. The channels keep their meaning: `latest` is the trunk and the stable line, `beta` holds
   experimental work from `alpha` that passed development, and `alpha` holds experimental work
   while it is developed. `main` carries experimental work only behind a switch, or not yet.
