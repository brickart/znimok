# TASK

Fix issue {{TASK_ID}}: {{ISSUE_TITLE}}

Pull in the issue using `gh issue view <ID>`. If it has a parent PRD, pull that in too.

Only work on the issue specified.

Work on branch {{BRANCH}}. Make commits and run tests.

# RESUME CHECK

**First — check if this issue is already closed:**

!`gh issue view {{TASK_ID}} --json state --jq '.state'`

If the state is `CLOSED`: output <promise>COMPLETE</promise> immediately and stop.

**Second — check for prior work on this branch:**

<branch-commits>
!`git log main..HEAD --oneline`
</branch-commits>

<prior-progress>
!`gh issue view {{TASK_ID}} --comments --jq '[.comments[-3:][].body] | join("\n---\n")' 2>/dev/null || echo "none"`
</prior-progress>

If branch-commits is **empty**: this is a fresh start — skip to CONTEXT and begin the task normally.

If branch-commits shows prior commits:
- Identify what is already complete
- If work is incomplete: continue from where it left off, then proceed to COMMIT
- If everything is already done: run `npm run typecheck && npm run test` to confirm, then `git commit --allow-empty -m "RALPH: verify complete — issue #{{TASK_ID}}"`, then output <promise>COMPLETE</promise> and stop

# CONTEXT

Here are the last 10 commits:

<recent-commits>

!`git log -n 10 --format="%H%n%ad%n%B---" --date=short`

</recent-commits>

# EXPLORATION

Explore the repo and fill your context window with relevant information that will allow you to complete the task.

Pay extra attention to test files that touch the relevant parts of the code.

# EXECUTION

If applicable, use RGR to complete the task.

1. RED: write one test
2. GREEN: write the implementation to pass that test
3. REPEAT until done
4. REFACTOR the code

# FEEDBACK LOOPS

Before committing, run `npm run typecheck` and `npm run test` to ensure the tests pass.

# COMMIT

Make a git commit. The commit message must:

1. Start with `RALPH:` prefix
2. Include task completed + PRD reference
3. Key decisions made
4. Files changed
5. Blockers or notes for next iteration

Keep it concise.

# THE ISSUE

If the task is not complete, leave a comment on the issue with what was done.

Check done marks of completed acceptance criteria.

Do not close the issue - this will be done later.

Once complete, output <promise>COMPLETE</promise>.

# FINAL RULES

ONLY WORK ON A SINGLE TASK.
