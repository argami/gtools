# team-lead

Orchestrate multi-developer task execution using Claude Code's Agent Teams. Spawns Developer-A, Developer-B, and a Reviewer agent, assigns tasks from a structured plan, manages parallel work via git worktrees, and enforces a rebase-only, linear-history workflow with ff-only merges.

**Prerequisite**: Your Claude Code session must have Agent Teams enabled:
```bash
export CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1
claude --teammate-mode auto
```

## Quick Start

```bash
/gtools:team-lead /path/to/tasks.md
```

The skill will:
1. **Resolve parameters**: read the tasks file, set up git worktrees (default), create a progress checkpoint
2. **Spawn teammates**: Developer-A, Developer-B, Reviewer (persistent for the session)
3. **Assign tasks**: send the first eligible task to the appropriate developer
4. **Wait for TASK DONE**: developers complete work, run tests, rebase, and report back
5. **Review & merge**: Reviewer approves or requests changes; Lead merges approved tasks into main
6. **Loop**: assign next eligible task, repeat until all done
7. **Cleanup**: remove worktrees, report completion

## Usage

### Basic (default: with worktrees)
```bash
/gtools:team-lead tasks.md
```
Creates persistent git worktrees at `<project>-worktrees/dev-a` and `<project>-worktrees/dev-b`. Developers work in parallel without stepping on each other's checked-out branches.

### Without worktrees (shared checkout)
```bash
/gtools:team-lead tasks.md no-worktrees
```
Developer-A and Developer-B share the project's working directory. Only one can have a branch checked out at a time — slower and more serialized, but uses less disk.

## Input: tasks.md Format

`team-lead` reads any Markdown plan and follows the structure it finds: phase order, task IDs, and any stated dependencies. It works out of the box with the file `/clavix:plan` generates:

```markdown
## Phase 1: Foundation

- [ ] **Add the notes repository** (ref: PRD: data access)
  Task ID: phase-1-repository-02
  ticket-id: NOTES-102
  > **Implementation**: Create `src/notes/repository.ts`; modify `tests/notes/repository.test.ts`.
  > **Details**: Implement `create`, `get`, `list`, `delete`. Depends on `phase-1-database-01`. Test: `npm test -- notes/repository` must pass green.
```

- **Task ID** becomes the branch name (`dev-a/phase-1-repository-02`) and the key in `progress.md`.
- **Implementation / Details** are copied verbatim to the developer, so put the exact test command in them: the developer must paste its output.
- **Order and dependencies** come from phase order and from anything the text states ("Depends on ...", "Independent of ..."). Tasks in the same phase that don't depend on each other run in parallel, one per developer.
- **Standards**: coding and testing conventions come from the plan's context section and your project's `CLAUDE.md` / `AGENTS.md`; if neither states them, `team-lead` asks you.
- **Owner hints** (optional): free text such as `Owner: Developer-A` anywhere in the task pins it to that developer; the Lead reads it as an instruction, there is no strict syntax. Without a hint, tasks are split evenly.
- **Other layouts** (for example `### Task 1: ...` headers with `**Depends on**` lines) also work: the Lead follows whatever structure the file has, and derives IDs from the headers (`task-1`, `task-2`) when there is no `Task ID:` line.

A complete, annotated example is in [`examples/tasks.md`](examples/tasks.md).

### Optional: Jira
- Add `ticket-id: PROJ-123` to a task and `team-lead` moves that ticket with the `acli` CLI: assigned and "In Progress" on assignment, "In Review" when sent to the Reviewer, back to "In Progress" on requested changes, "Done" after the merge. Tasks without a `ticket-id` are skipped.
- Status names differ between Jira projects. Override them with one line anywhere in the file: `jira-statuses: in-progress=Doing, in-review=Code Review, done=Closed`. A name that does not exist in your workflow makes the transition fail (it is logged and the ticket does not move).
- A failed Jira call never blocks the run.

## Workflow: Linear History, Parallel Work

### Branch Naming
Each task gets its own branch:
- Developer-A: `dev-a/phase-1-repository-02`, etc.
- Developer-B: `dev-b/phase-1-validation-03`, etc.

### Worktrees (Default)
Each developer has a dedicated, persistent git worktree:
- `<project>-worktrees/dev-a/` — Developer-A's checkout
- `<project>-worktrees/dev-b/` — Developer-B's checkout
- `<project>/` — Lead's checkout (used only for merges)

**Benefit**: Developers can work in parallel without blocking each other. While Developer-B is finishing Task 2, Developer-A can already start Task 3 (after Task 1 is merged) in their own worktree.

### Rebase-Only Workflow (No Merge Commits)
The workflow enforces a **linear history** with no merge commits:

1. **On task assignment**: developer fetches, checks out main, then creates their task branch
2. **While working**: if main moves (another task merged), developer rebases immediately:
   ```bash
   git fetch origin
   git rebase origin/main
   ```
   Resolves conflicts, re-runs tests, then continues
3. **Before review**: final rebase + final test run
4. **On approval**: Lead merges with `git merge --ff-only` (fast-forward only)
5. **Result**: every commit in main is a buildable, coherent step; no hidden "merge" commits

### Parallel Execution Example
```
main ──●── (task 1 merged, base moved)
        \
         ●  dev-a/task-2 checks out, rebases onto new main, continues
        \ \
         \ ●  dev-b/task-3 also checks out in their worktree, works independently
          \ \
           ●─●──  both finish, get reviewed in parallel, merged in order

main ──●──●────●  (linear history)
```

## Output: progress.md Checkpoint

The skill creates a `progress.md` file (colocated with tasks.md) to track resumability:

```markdown
# Progress

Base branch: main
Tasks file: tasks.md
Worktrees: true

## Done
- phase-1-database-01 ✅ (APPROVED, merged)

## In Progress
- phase-1-repository-02 🔄 (awaiting review) [branch: dev-a/phase-1-repository-02]

## Pending
- phase-1-validation-03
- phase-2-api-01
```

If your session is interrupted, run the skill again with the same `tasks.md` — it will **resume from the checkpoint**, re-spawn teammates, and continue from where it left off.

## Review Checklist

The Reviewer applies this checklist per task:

- **Branch hygiene**:
  - Is the branch rebased onto main (no merge commits)? ✓
  - Are commits atomic and coherent (not one giant commit, not broken steps)? ✓
  - Branch name matches `dev-a/<task-id>` or `dev-b/<task-id>`? ✓

- **Correctness**: Does the code implement the spec correctly?
- **Tests**: Do all tests pass? Are new tests added where appropriate?
- **Style**: Does it follow project conventions (from CLAUDE.md or tasks.md)?

**Verdict**:
- **✅ APPROVED** → Lead merges to main
- **❌ CHANGES REQUESTED** → Reviewer lists specific issues; developer fixes and resubmits

## Examples

### Simple linear flow
```bash
/gtools:team-lead tasks.md

# Phase 1 (all sequential):
# Task 1 → approved → merged → Task 2 assigned → approved → merged → Task 3 assigned → ...
```

### Parallel execution
```bash
/gtools:team-lead tasks.md

# Phase 1: Task 1 (Developer-A) + Task 2 (Developer-B) run in parallel
# → Task 1 finishes first → approved → merged
# → Task 2 still working, rebases onto updated main (with Task 1's commits)
# → Task 2 finishes → approved → merged
# → Phase 2 tasks now eligible, assigned to developers in parallel
```

### Interrupted session
```bash
# First run
/gtools:team-lead tasks.md
# → Completes Task 1, Task 2 is in progress and unfinished

# Session interrupted, reconnect later
/gtools:team-lead tasks.md
# → Resumes: re-spawns teammates, continues Task 2 on the same branch
# → progress.md shows what was done, what's pending
```

### Without worktrees (shared checkout)
```bash
/gtools:team-lead tasks.md no-worktrees
# → Both developers share the project's working directory
# → Only one can have a branch checked out at a time
# → Lead serializes git commands to avoid collisions
# → Slower, but uses same disk space as a normal checkout
```

## Important Notes

### Linear History is Non-Negotiable
The workflow **never uses `git merge --no-ff` or manual merges**. Every merge is `--ff-only` and fast-forwardable. This ensures:
- Every commit on main is meaningful and independently testable
- No "merge commits" obscure the actual work
- `git log --oneline main` is clean and readable

### Rebase = Re-test
Whenever a developer rebases (because main moved), they **must re-run tests after rebasing**. The skill requires this before approving a task. This catches subtle issues where a sibling task's changes interacted with yours.

### No Force-Push to Main
The skill never force-pushes main. All merges are ff-only, so if an ff-only merge fails (main moved since approval), the developer rebases and resubmits — no history rewriting.

### Merge Serialization
Only one merge to main happens at a time. If both developers finish around the same time:
1. First approval → merged immediately
2. Second approval → queued until first merge completes
3. Then second developer's branch is rebased onto the new main tip and merged

This prevents race conditions and keeps history linear.

### Agent Teams Requirement
This skill requires Claude Code's Agent Teams feature:
```bash
# Enable when starting Claude Code
export CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1
claude --teammate-mode auto
```

Without it, the skill will error early and ask you to enable Agent Teams.

## Troubleshooting

### "Base branch moved — rebase required"
The Reviewer rejected your task saying the branch is stale. Main advanced while you were working. Rebase onto main and re-run tests:
```bash
git fetch origin
git rebase origin/main
# Re-run your test command
```
Then message the Lead "TASK DONE" again (developer does this as part of their workflow).

### "No teams available" / Agent Teams error
Ensure you started Claude Code with Agent Teams enabled:
```bash
export CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1
claude --teammate-mode auto
```
Then restart and try again.

### Worktree conflicts
If you're using `no-worktrees` mode and get "another process is using this directory", the Lead is mid-merge. Wait for the Lead to finish, then retry.

### "Session interrupted mid-task"
Run `/gtools:team-lead tasks.md` again. It will:
1. Read `progress.md` to see what was done
2. Re-spawn teammates
3. Resume the in-progress task from its branch
4. Continue from there

All uncommitted work on the branch is preserved.

## Advanced: Custom Conventions

The skill derives coding standards, testing frameworks, and conventions from:
1. **tasks.md**: if it specifies "All code must pass `eslint`" or "Use pytest", the skill includes those
2. **CLAUDE.md** in the project root: project-wide conventions
3. **Default**: if neither source specifies, the skill asks you before spawning

You can customize this by:
- Adding a "## Development Standards" section to your tasks.md
- Creating a CLAUDE.md in your project with standards, testing framework, code style, etc.

## See Also

- **[squash-branch](../squash-branch/)** — Consolidate commits before/after team tasks
- **[post-push-review](../post-push-review/)** — Auto-fix PR review comments
- **[CLAUDE.md](../../CLAUDE.md)** — Developer guide for multi-agent workflows
