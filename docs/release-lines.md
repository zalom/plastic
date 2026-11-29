# Release lines and channels

Plastic uses trunk-based development. `main` is the trunk: it holds the code that is installed,
and every finished change lands on it. `alpha` holds experimental work on its way to `main`, and that work
reaches `main` behind a config switch that is off by default, so `main` stays releasable while
the work is tried. The owner ruled this flow on 29 November 2026. It replaces the flow of 24
November 2026, in which `beta` held the line being tested and `main` took `beta` on the owner's
word.

A push to `alpha`, `beta`, or `main` is the release: `.github/workflows/publish.yml` creates
the tag and the GitHub release for a version that has no tag yet. A push whose version already
has a tag publishes nothing. `install.sh` and `plastic update` install from those releases.

| Branch | Channel | Version | What it holds |
| --- | --- | --- | --- |
| `main` | `latest` | no suffix | The trunk: the installed code. Every change lands here, and experimental work sits behind a switch that is off by default. |
| `alpha` | `alpha` | `-alpha.N` | Experimental work on its way to `main`. |
| `beta` | `beta` | `-beta.N` | A pre-release of `main` that the owner cuts to try a release. It takes no change of its own. |

`bin/release-check` enforces the branch-to-suffix pairing, and the test workflow runs the suite
on every push and every pull request to the three branches.

## The rules

1. **Every change has its own pull request.** A change lands on its branch once CI passes.
2. **`main` is the trunk.** A fix or a finished change goes to `main`, and `main` is always
   releasable.
3. **Experimental work starts on `alpha`.** It reaches `main` behind a config switch in
   `lib/plastic/config/defaults.rb` that is off by default, with tests for the switch on and off.
   A user of `main` gets the experimental behavior only after turning the switch on. A migration
   that is experimental ships behind its switch as well.
4. **What ships is useful to every user.** Plastic is open source. A fix for the data of one
   store, such as the owner's own, runs once from a source checkout against that store and never
   merges into `alpha`, `beta` or `main`, not even behind a switch. The owner ruled so on 29
   November 2026.
5. **The owner turns a switch on by default.** Once the owner makes the work the default, the
   default turns on, and a later change removes the switch and the old path.
6. **`alpha` follows `main`.** After each change lands on `main`, `main` is merged into `alpha`.
7. **A release is cut on the owner's word.** Raising the version in `package.json` on a branch
   is what publishes a release from it.
8. **A branch moves only by a merge or a fast-forward.** No branch is force-pushed, and a pushed
   branch is never rebased.

A clean install and an update from the previous release prove each release, as the section
[Prove a release before the push](#prove-a-release-before-the-push) says.

## Merge one branch into another

Each branch keeps its own version in `package.json`. When a merge between two branches stops on
that file, keep the version of the branch that receives the merge. In `CHANGELOG.md`, keep the
lines of both sides. Make each merge by its own pull request, so CI runs the suite on the result.

## Bring experimental work from alpha to main

1. On `alpha`, put each piece of experimental work behind a switch that is off by default, with
   tests for both values. If work that only one store needs has reached `alpha`, remove it first,
   as rule 4 says. The merge in the next step brings all of `alpha`, so no piece may be left
   without its switch.
2. Branch from `main` and merge `alpha` into that branch, keeping the version of `main`.
3. Open a pull request into `main` and merge it once CI passes. The version on `main` already
   has its tag, so the push publishes nothing.
4. Merge `main` into `alpha` by its own pull request, keeping the version of `alpha`.

## Release main

1. On the owner's word, branch from `main`. Move the entries under `## Unreleased` in
   `CHANGELOG.md` to a heading for the new version, set `package.json` to that version with no
   suffix, and commit `chore: release X.Y.Z`. A fix to a stable release takes the next patch
   version.
2. Prove the release with the two installs of the next section.
3. Open a pull request into `main` and merge it once CI passes. The push to `main` publishes the
   release.
4. Merge `main` into `alpha` by its own pull request, keeping the version of `alpha`.

## Release a beta

To try a release before it goes stable, the owner can cut a beta of `main`.

1. Branch from `beta`, merge `main` into that branch, set `package.json` to the next `-beta.N`
   version, and commit `chore: release X.Y.Z-beta.N`.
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
5. The channels keep their meaning: `latest` is the trunk, `beta` is a pre-release of `main`,
   and `alpha` holds experimental work that `main` carries only behind a switch, or not yet.
