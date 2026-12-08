---
name: pr-history-cleanup
description: Squash and regroup the commits on the current PR branch into a clean, reviewable history, then force-push it to origin. Proposes the new history shape first, applies it with a backup ref, checks the final code is byte-for-byte unchanged and that nobody else pushed to the branch, and force-pushes with a lease. Use whenever the user wants to clean up, tidy, squash, regroup, reorganise or rewrite the commits on a branch or PR, fold fixup or review-fix commits into the commits they fix, "make the history readable before review", or force-push a cleaned branch, even if they only say "squash this" or "clean up my commits".
metadata:
  version: 0.1.0
---

# PR history cleanup

Rewrite the commits on the current branch into a history a reviewer can read commit by commit, without changing the code the branch ends at, and push it.

The whole point is that the rewrite is **safe and boring**: the final tree is identical to what was there before, nobody else's work is dropped, and the old history is one command away. A tidy history that silently lost a line, or overwrote a teammate's push, is worse than the messy one.

Four steps, two of which wait for the user:

1. Suggest the new history shape. **Wait for OK.**
2. Apply it (local only, backup kept).
3. (2.5) Check for regressions. Say nothing more than one line if there are none.
4. Force-push. **Wait for OK.**

Ask with the agent's structured question tool when it has one (for example `AskUserQuestion` in Claude Code), so each gate is a clear choice rather than a chat reply. Put what the user is judging (the proposed shape, the commit list being pushed) above the question as plain text; keep the question itself short.

## Step 0: Context and early refusals

Gather, in parallel where you can:

- `git branch --show-current`, `git status --porcelain`
- the base branch: `gh repo view --json defaultBranchRef -q .defaultBranchRef.name` (fall back to `origin/HEAD`). If the branch is stacked on another feature branch (an open PR's `baseRefName` from `gh pr view --json baseRefName`, if there is one), that is the base instead.
- `git fetch origin <base> <branch>` so both refs are current
- `MB=$(git merge-base HEAD origin/<base>)` and the commits to rewrite: `git log --reverse --format='%h %an <%ae>%n  %s' $MB..HEAD` and `git log --reverse --stat $MB..HEAD` for what each touches
- the repo's commit conventions: its CLAUDE.md / CONTRIBUTING, and `git log -20 --format=%B origin/<base>` (ticket prefixes like `ENG-123456`, trailers, subject style)

Stop, and say why, when:

- the branch is the default branch, `main` or `master`. Rewriting shared history there is never what a PR cleanup means.
- the working tree is dirty. The rewrite resets the branch, so uncommitted work would be at risk. Ask the user to commit or stash it first.
- there are fewer than two commits ahead of base. There is nothing to regroup.
- **the remote has diverged**: `origin/<branch>` exists and is not an ancestor of `HEAD` (`git merge-base --is-ancestor origin/<branch> HEAD` fails). Someone pushed commits the local branch does not have, and a force-push would delete them. Show those commits (`git log HEAD..origin/<branch>`) and stop. The user decides whether to pull them in first. Checking this now, not only before the push, saves proposing a shape that would have to be redone.

Also note, without stopping: if other remote branches contain these commits (`git branch -r --contains <first commit>` lists something besides this branch), those branches are stacked on this one and will need a rebase after the push. Mention it in the step 1 proposal.

## Step 1: Suggest the new history shape

Read the commits and their diffs, and group them into the commits a reviewer would want to read. Good groupings:

- **One commit per logical change**: a schema change, then the code that uses it, then the UI. Each should make sense on its own.
- **Tests go with the code they test**, in the same commit, unless the repo's convention says otherwise.
- **Fixups fold into the commit they fix**: "fix typo", "review fixes", "rubocop", "oops" disappear into the commit that introduced the thing they fix.
- **A commit and its revert cancel out**, and so does WIP debugging that was later removed.
- **Merges of the base into the branch disappear.** The rewrite replays only the branch's own commits on the same merge base, so the base's changes are not part of any new commit.

Keep the original order unless reordering makes the groups coherent. Every reorder is a chance for a conflict, so prefer fewer.

Write each new commit's message in the repo's convention. Keep the meaning of the originals, not their noise. Carry over trailers (`Co-Authored-By:`, `Signed-off-by:`, ticket references) from every commit folded in, de-duplicated. Each new commit keeps the author of its originals; when a group mixes authors, use the author of most of its changes and add the others as `Co-authored-by:` trailers.

Present the shape above the question, as a mapping from new to old:

```
Base: origin/master @ 1a2b3c4 (merge base, unchanged)

New history (3 commits, was 9):

1. ENG-123 Add widget table and model
   <- a1b2c3d Add widgets migration
   <- d4e5f6a WIP model
   <- 0f9e8d7 fix migration typo

2. ENG-123 Expose widgets over the API, with specs
   <- 7c6b5a4 widgets controller
   <- 3e2d1c0 specs
   <- 9a8b7c6 review fixes

3. ENG-123 Show widgets in the dashboard
   <- 5f4e3d2 dashboard UI

Dropped (net zero): 8b7a6c5 debug logging, 2c1d0e9 Revert "debug logging"
Dropped (base merge): 6d5c4b3 Merge branch 'master' into ENG-123-widgets
```

Then ask, header `Shape`: "Apply this history to `<branch>` locally?", options: `Apply it` · `Change something` (the box says what) · `Cancel`. On a change, revise and ask again. Nothing has been written yet.

## Step 2: Apply

**Back up first**, so any outcome is reversible:

```bash
BACKUP=refs/pr-history-cleanup/<branch>/$(date +%Y%m%d-%H%M%S)
git update-ref "$BACKUP" HEAD
OLD_REMOTE=$(git rev-parse --verify -q origin/<branch>)   # empty if never pushed
```

**Fast path, everything into one commit, no reorder**:

```bash
git reset --soft "$MB" && git commit -F <message-file> --author="<author>"
```

**General path, grouped commits**: rebuild on the merge base, one group at a time, cherry-picking without committing so each group becomes exactly one commit:

```bash
git reset --hard "$MB"
# for each new commit, in order:
git cherry-pick --no-commit <old commits of this group, oldest first>
git commit -F <message-file> --author="<author>"
```

Leave merge commits out of the pick list. Write each message to a temporary file and pass `-F`, since messages hold newlines and backticks that do not survive `-m`. An agent cannot drive an interactive editor, so do not use interactive flags (`rebase -i`, `add -p`).

**On a conflict**, do not resolve it by guessing. Run `git cherry-pick --abort` if needed, then `git reset --hard "$BACKUP"`, and tell the user which group conflicted and why (usually a reorder). Offer a shape that keeps those commits in their original order.

If `git commit` fails with "Author identity unknown", pass the identity of the branch's own commits with `-c user.name=... -c user.email=...` for that command. Never change the user's git config.

## Step 2.5: Potential regressions

Two checks. If both pass, say so in one line ("Final tree identical to the backup; origin has nothing we don't.") and go straight to step 3.

**The final tree changed.** A regroup must not change the code:

```bash
git diff --quiet "$BACKUP" HEAD
```

Any difference is a hard stop. Show `git diff --stat "$BACKUP" HEAD` and the diff itself, restore with `git reset --hard "$BACKUP"`, and explain what went wrong. Do not push a branch whose code differs from what the user reviewed and approved.

**The remote diverged since step 0.** Fetch again (`git fetch origin <branch>`) and check that `origin/<branch>` still points at `$OLD_REMOTE`. If it moved, someone pushed in the meantime. Stop and show `git log $OLD_REMOTE..origin/<branch>`. The local rewrite stays (the backup is there too); the user decides what to do with the new commits.

## Step 3: Force-push

Show what will happen, above the question:

```
origin/<branch>: <old short sha> -> <new short sha>
Old history: 9 commits   New history: 3 commits (listed above)
Backup: refs/pr-history-cleanup/<branch>/20261208-170512
```

Ask, header `Push`: "Force-push `<branch>` to `origin/<branch>`?", options `Push it` · `Not yet`. "Not yet" leaves the rewrite local, and the backup tells them how to undo it.

Push with a lease pinned to the sha checked in step 2.5, so a push that lands in between is refused rather than overwritten:

```bash
git push --force-with-lease=<branch>:"$OLD_REMOTE" origin <branch>
```

For a branch that was never pushed, `OLD_REMOTE` is empty: push with `git push -u origin <branch>` instead (nothing to overwrite). Never push to the default branch, and never with a bare `--force`.

After the push, report:

- the new commit list (`git log --oneline $MB..HEAD`)
- the backup ref and the one-line undo: `git reset --hard <backup> && git push --force-with-lease=<branch>:<new sha> origin <branch>`
- if a PR is open, that GitHub will show a force-push on it, and review comments on lines that moved may show as outdated
- any stacked branches from step 0 that now need a rebase

The backup ref is local and stays until the user deletes it (`git update-ref -d <backup>`). Mention that, don't delete it.
