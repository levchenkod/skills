---
name: pr-history-cleanup
description: Squash and regroup the commits on a PR branch into a clean, reviewable history, then force-push it. Proposes the new shape first, keeps a backup, checks the final code is unchanged and nobody else pushed, and pushes with a lease. Use when the user wants to clean up, tidy, squash, regroup or rewrite a branch's commits, fold fixups into the commits they fix, or make the history readable before review, even if they only say "squash this" or "clean up my commits".
metadata:
  version: 0.1.0
---

# PR history cleanup

Rewrite the branch's commits so a reviewer can read them one by one. The final code must not change.

Keep it safe:
- The final tree stays identical.
- Nobody else's commits are lost.
- The old history is one command away.

Steps:
1. Propose the new shape. **Wait for OK.**
2. Apply it locally, with a backup.
3. Check for regressions. If there are none, say so in one line.
4. Force-push. **Wait for OK.**

Ask with the agent's question tool if it has one (`AskUserQuestion` in Claude Code). Show what the user judges above the question. Keep the question short.

## 0. Context

Gather:
- `git branch --show-current` and `git status --porcelain`.
- The base: the open PR's `baseRefName` (`gh pr view --json baseRefName`), else the default branch (`gh repo view --json defaultBranchRef`, else `origin/HEAD`).
- `git fetch origin <base> <branch>`.
- `MB=$(git merge-base HEAD origin/<base>)`.
- The commits: `git log --reverse --stat $MB..HEAD`, with authors and full messages.
- The repo's commit style: its docs, and `git log -20 --format=%B origin/<base>`.

Stop and say why if:
- The branch is the default branch, `main` or `master`.
- The tree is dirty. Ask the user to commit or stash first.
- There are fewer than two commits to regroup.
- **The remote diverged.** `git merge-base --is-ancestor origin/<branch> HEAD` fails, so someone pushed commits you don't have. Show them (`git log HEAD..origin/<branch>`) and stop. The user decides what to do.

If other remote branches contain these commits (`git branch -r --contains <first commit>`), they are stacked on this one. Say they will need a rebase.

## 1. Propose the shape

Group the commits the way a reviewer wants to read them:
- One commit per logical change.
- Tests go with the code they test.
- Fixups ("typo", "review fixes", "lint") fold into the commit they fix.
- A commit and its revert both drop out.
- Merges of the base drop out.

Keep the original order when you can. Each reorder can cause a conflict.

Messages:
- Follow the repo's style.
- Keep the meaning, drop the noise.
- Keep every trailer (`Co-Authored-By:`, `Signed-off-by:`, ticket refs) once.
- Keep the original author. If a group mixes authors, use the main one and add the others as `Co-authored-by:`.

Show the shape as new commits mapped to old ones:

```
Base: origin/master @ 1a2b3c4

New history (3 commits, was 9):

1. ENG-123 Add widget table and model
   <- a1b2c3d Add widgets migration
   <- d4e5f6a WIP model
   <- 0f9e8d7 fix migration typo

2. ENG-123 Expose widgets over the API, with specs
   <- 7c6b5a4 widgets controller
   <- 3e2d1c0 specs
   <- 9a8b7c6 review fixes

Dropped: 8b7a6c5 debug logging + its revert; 6d5c4b3 merge of master
```

Ask (header `Shape`): "Apply this history to `<branch>` locally?" Options: `Apply it`, `Change something`, `Cancel`. On a change, revise and ask again.

## 2. Apply

Back up first:

```bash
BACKUP=refs/pr-history-cleanup/<branch>/$(date +%Y%m%d-%H%M%S)
git update-ref "$BACKUP" HEAD
OLD_REMOTE=$(git rev-parse --verify -q origin/<branch>)   # empty if never pushed
```

One commit, no reorder:

```bash
git reset --soft "$MB" && git commit -F <msg-file> --author="<author>"
```

Several commits:

```bash
git reset --hard "$MB"
# per new commit, in order:
git cherry-pick --no-commit <its old commits, oldest first>
git commit -F <msg-file> --author="<author>"
```

Notes:
- Skip merge commits.
- Write messages to a temp file and use `-F`.
- Don't use interactive flags (`rebase -i`, `add -p`). An agent can't drive the editor.
- On a conflict, don't guess. Abort, run `git reset --hard "$BACKUP"`, and say which group conflicted. Offer a shape that keeps the original order.
- If git says "Author identity unknown", pass `-c user.name=... -c user.email=...` from the branch's commits. Never change git config.

## 3. Check for regressions

**Code changed.** This must print nothing:

```bash
git diff --quiet "$BACKUP" HEAD
```

If it fails, stop. Show the diff, run `git reset --hard "$BACKUP"`, and explain.

**Remote moved.** Run `git fetch origin <branch>`. `origin/<branch>` must still equal `$OLD_REMOTE`. If not, stop and show `git log $OLD_REMOTE..origin/<branch>`. Keep the local rewrite.

If both pass, say: "Final tree identical; origin unchanged."

## 4. Force-push

Show:

```
origin/<branch>: <old sha> -> <new sha>
Commits: 9 -> 3
Backup: <backup ref>
```

Ask (header `Push`): "Force-push `<branch>` to `origin/<branch>`?" Options: `Push it`, `Not yet`.

```bash
git push --force-with-lease=<branch>:"$OLD_REMOTE" origin <branch>
```

If the branch was never pushed, use `git push -u origin <branch>`. Never push to the default branch. Never use a bare `--force`.

Then report:
- The new commits (`git log --oneline $MB..HEAD`).
- The backup ref, and how to undo: `git reset --hard <backup> && git push --force-with-lease=<branch>:<new sha> origin <branch>`.
- If a PR is open: it will show a force-push, and comments on moved lines may show as outdated.
- Stacked branches that need a rebase.

Keep the backup ref. The user deletes it with `git update-ref -d <ref>`.
