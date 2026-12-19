# docsort

A native macOS app that files documents from inbox folders into an archive. One user, one Mac.

## How we work

- Work in your own worktree, on a branch; the main checkout stays on `master`. Decide yourself whether a task needs
  subagents: small things you do yourself. A fresh subagent always does the independent review.
- Settle implementation details yourself. Product behaviour, look, architecture and big trade-offs are the user's:
  ask (or, if another session briefed you, report the question back), one question at a time, with your
  recommendation.
- Done means: a failing test first for new behaviour, `scripts/check.sh` passes, and a fresh `reviewer` subagent has
  reviewed the branch with its blocking findings fixed. Then report in a few lines, outcome first: the commit you
  checked, what works, what isn't verified. When something visible changed, say how to try it.
- Nothing reaches `master` without the user's yes. If another session started you or you are a subagent, never
  merge, push `master` or start sessions: report back. Landing merges exactly the reported commit (`--no-ff`) and
  pushes, without rerunning checks unless the merge wasn't clean; the merge commit's body says what landed, what was
  checked and what wasn't.
- Commits: small steps, unsigned on branches (`git -c commit.gpgsign=false commit`: signing needs 1Password), no
  `Co-Authored-By` lines.

## Paper trail: what the user says sticks

- `docs/decisions.md` holds the user's decisions only: what they said or approved, dated, in their words where
  possible. Follow them. Record one when the user settles something. Never record an agent's own choice there; if an
  entry looks wrong, ask the user.
- `docs/lessons.md` holds the few agent realizations that later work depends on. Most belong in a code comment or a
  commit body instead.
- Before changing an area, read its decisions, its spec in `docs/design/ux.md` and the `git log` of its files: commits
  carry intent. Don't undo what the user decided or what recent commits did on purpose.

## Safety

- Only `AppLaunchMode.standard` may touch the user's settings, folders, history or Trash; tests, previews and fixtures
  run in inert environments.
- Nothing captures the Mac's screen (decision `agent-tooling`): macOS would ask the user for a permission they won't
  grant. To look at a view, render its SwiftUI preview (`docs/testing.md`); otherwise ask the user to look.
- The repository is public. Sample data is invented from scratch, never derived from the user's files, names or
  screenshots, and checked by an independent review before it is pushed (decisions `no-real-data-in-repo`,
  `screenshots-stay-private`).

## Checks

- `scripts/check.sh` runs every check; run it before reporting done.
- Hosted tests (`xcodebuild test`) run only through `scripts/xctest.sh`, one run per Mac at a time.
- UI tests take over keyboard and screen: run one focused test, once, at the end (decision `targeted-ui-tests`).
- Running the app, its logs, UI tests, hung test runs, previews: `docs/testing.md`.
