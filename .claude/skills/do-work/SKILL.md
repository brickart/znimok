---
name: do-work
description: Implement a single GitHub issue end-to-end — fetch the issue, build context, work red-green-refactor, review, verify acceptance criteria, commit, and open a pull request that auto-closes the issue on merge. Use when the user says "do work on #N", "implement issue #N", "work the issue #N", or gives an issue number to build.
---

# Do Work

Implement **one** GitHub issue from number to closed. Work only on the issue given.

## Quick start

User gives an issue number (e.g. `#15`). Run the workflow below for that issue only.

## Workflow

### 1. Fetch the issue

- `gh issue view <N> --comments` — read title, body, acceptance criteria, labels.
- If the state is already `CLOSED`, stop and tell the user.
- If it references a parent PRD or linked issue, pull that in too (`gh issue view <parent>`).
- Re-read the last comments — prior runs may have left progress notes.

### 2. Build context

- Read **`CONTEXT.md`** at the repo root for the domain glossary; use its exact vocabulary in test names, code, and the issue comment. See `docs/agents/domain.md`.
- Read **`docs/adr/`** entries that touch the area you're changing. If your work contradicts an ADR, surface it instead of silently overriding.
- Explore the codebase for the files and **test files** the issue touches. Fill your context window before writing code.
- Restate the issue's acceptance criteria as a checklist you'll verify against.

### 3. Branch & mark in progress

- If on `main`, create a branch first: `git checkout -b issue-<N>-<slug>`.
- Check `git log main..HEAD --oneline` for prior work on an existing branch and continue from there.
- Move the issue's project card to **In progress**:
  `.claude/skills/do-work/scripts/set-project-status.sh <N> "In progress"`

### 4. Implement red-green-refactor

Use the [tdd](../tdd/SKILL.md) skill. Work in **vertical slices**, one behavior at a time:

```
RED:   write ONE test for the next behavior → it fails
GREEN: minimal code to pass that test → it passes
REPEAT until the acceptance criteria are covered
REFACTOR once green — extract duplication, deepen modules; never refactor while red
```

Don't write all tests up front (horizontal slicing). Test observable behavior through public interfaces.

### 5. Feedback loops

Before committing, run the project's build + tests and get them green:

- Swift/macOS app → use XcodeBuildMCP (`test_sim` / `build_sim`, or `swift test` for packages). See the `xcodebuildmcp-cli` skill.
- JS workspaces → `pnpm turbo run typecheck test` (or the relevant package's scripts).

Fix failures before moving on.

### 6. Review what you implemented

Self-review the diff (`git diff main...HEAD`) for correctness and clarity:

- Does it match the issue's intent? Are edge cases and new behaviors tested?
- Reduce nesting/duplication, clarify names, remove obvious comments — without changing behavior.
- Watch for unsafe casts, leaked credentials, injection. Apply repo coding standards.

For a deeper pass, suggest the user run `/code-review`.

### 7. Verify acceptance criteria

Go through the checklist from step 2. For each item, confirm it's actually satisfied (by a passing test or observed behavior). If any criterion can't be met, stop and report it rather than claiming done.

### 8. Mark progress & commit

- Comment on the issue with what was done and check off completed acceptance criteria: `gh issue comment <N> --body "..."`.
- Commit on the branch with a concise message: task completed, key decisions, files changed. End with the required `Co-Authored-By` trailer.

### 9. Open a pull request

Only after all acceptance criteria are verified and tests are green:

- Push the branch: `git push -u origin <branch>`.
- Ensure the `agent-built` label exists (create once, ignore error if present):
  `gh label create agent-built --color 5319E7 --description "PR implemented by the do-work skill" 2>/dev/null || true`
- Open the PR with the `agent-built` label and a body that auto-closes the issue on merge — include `Closes #<N>`:
  ```
  gh pr create --base main --head <branch> --label agent-built --title "<concise title>" --body "$(cat <<'EOF'
  Closes #<N>

  ## What changed
  - ...

  ## Acceptance criteria
  - [x] ...

  🤖 Generated with [Claude Code](https://claude.com/claude-code)
  EOF
  )"
  ```
- Move the issue's project card to **In review**:
  `.claude/skills/do-work/scripts/set-project-status.sh <N> "In review"`
- Report the PR URL to the user. **Do not merge** — leave that to review. The issue closes (and you can move the card to Done) on merge.

If anything is incomplete, **do not open the PR** — leave the progress comment on the issue, leave the card in **In progress**, and report what's blocking.

## Rules

- Work on a **single** issue only.
- Never open a PR with failing tests or unmet criteria.
- The issue closes on **merge**, not before — via `Closes #<N>` in the PR body.
- Use the `CONTEXT.md` glossary's terms; flag ADR conflicts.

## Setup

Moving project cards needs Projects access. `set-project-status.sh` uses the
`GITHUB_TOKEN` from the repo's `.env` (preferred), falling back to the default
`gh` login. Whichever it uses must be able to read/write Projects v2:

- **Fine-grained PAT in `.env`** — grant the **Projects** account permission
  (Read and write) to that token at github.com/settings/tokens.
- **Default `gh` login** — `gh auth refresh -s project` (interactive).

If neither is granted, continue the workflow and just report that the card
wasn't moved.
