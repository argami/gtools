# team-lead

Run a whole `tasks.md` plan with Claude Code's Agent Teams: the Lead (you) coordinates **Developer-A**, **Developer-B** and a **Reviewer**. Developers work in parallel git worktrees; every task is reviewed, then merged by the Lead with a fast-forward, so history stays linear. The protocol lives in [SKILL.md](SKILL.md); this page is the user guide.

**Prerequisite**: start Claude Code with Agent Teams enabled:

```bash
export CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1
claude --teammate-mode auto
```

## Quick start

```text
/gtools:team-lead path/to/tasks.md              # worktrees (default)
/gtools:team-lead path/to/tasks.md no-worktrees # developers share the checkout
```

The skill reads the plan, creates a `progress.md` checkpoint next to it, spawns the three teammates once, assigns every eligible task, forwards finished work to the Reviewer, merges approved branches, and repeats until all tasks are merged. It then shuts the teammates down and removes the worktrees.

## Input: tasks.md

`team-lead` reads any Markdown plan and follows the structure it finds. It works out of the box with the file `/clavix:plan` generates; a complete example is in [`examples/tasks.md`](examples/tasks.md).

```markdown
## Phase 1: Foundation

- [ ] **Add the notes repository** (ref: PRD: data access)
  Task ID: phase-1-repository-02
  ticket-id: NOTES-102
  > **Implementation**: Create `src/notes/repository.ts`; modify `tests/notes/repository.test.ts`.
  > **Details**: Implement `create`, `get`, `list`, `delete`. Depends on `phase-1-database-01`. Test: `npm test -- notes/repository` must pass green.
```

- **Task ID** becomes the branch name (`dev-a/phase-1-repository-02`) and the key in `progress.md`. Other layouts also work (for example `### Task 1:` headers; IDs are then `task-1`, `task-2`).
- **Implementation / Details** go to the developer verbatim. Put the exact test command in them: the developer must paste its output.
- **Order and dependencies** come from phase order and from anything the text states ("Depends on ...", "Independent of ..."). Independent tasks run in parallel, one per developer; split evenly unless the text says `Owner: Developer-A` (free text, no strict syntax).
- **File overlap**: tasks whose Implementation text lists the same files never run in parallel; the second waits for the first to merge (noted in `progress.md`).
- **Decision tasks** ("obtain sign-off ...") are not coded first: the Lead asks you, records your answers under `## Decisions`, and passes them to later tasks.
- **Standards**: coding and testing conventions come from the plan and your project's `CLAUDE.md` / `AGENTS.md`; if neither states them, you are asked before anything starts.

### Optional: Jira

Add `ticket-id: PROJ-123` to a task and the Lead moves the ticket with the `acli` CLI: In Progress on assignment, In Review when sent to the Reviewer, back to In Progress on requested changes, Done after the merge. Tasks without a ticket are skipped, and a failed Jira call never blocks the run.

Status names differ between projects. Override them with one line anywhere in the file: `jira-statuses: in-progress=Doing, in-review=Code Review, done=Closed`. A name that does not exist in your workflow makes the transition fail (logged, ticket not moved).

## How it works

- **Branches**: `<dev-a|dev-b>/<task-id>`, cut from the base branch, which is whatever branch is checked out when you start (a feature branch is fine). If it has an upstream the Lead fetches and pushes; otherwise everything stays local (`Remote sync` in `progress.md`).
- **Worktrees**: each developer has a persistent worktree at `<project>-worktrees/dev-a` or `dev-b`; the project folder is used only by the Lead for merges. Without worktrees, only one party touches git at a time.
- **Rebase only**: when the base moves (another task merged), the developer rebases immediately and re-runs tests; once more right before reporting `TASK DONE`. No merge commits.
- **Review gate**: the Reviewer checks the branch hygiene (rebased on the base tip, atomic commits, branch name), correctness, style and tests, and answers `✅ APPROVED` or `❌ CHANGES REQUESTED` with specific issues.
- **Merge**: only the Lead merges, one at a time, with `git merge --ff-only`. If the base moved after approval, the developer rebases and the task is reviewed again; nothing is forced.
- **Commit gate**: developers go through the plugin's pre-commit hook with `before-commit.sh --approve` (the Reviewer gate replaces the per-commit review).

## progress.md and resuming

```markdown
# Progress
Base branch: main
Tasks file: tasks.md
Worktrees: true
Remote sync: push
Current base tip: 5f81744

## Decisions
- SHORT contract: deprecate explicitly (decided by the user)
## Done
- phase-1-database-01 ✅ (APPROVED, merged @ d0ee395)
## In Progress
- phase-1-repository-02 🔄 (awaiting review) [branch: dev-a/phase-1-repository-02]
## Pending
- phase-1-validation-03
## Serialization notes
- phase-2-pagination-02 waits for phase-1-repository-02: both touch src/notes/repository.ts
```

If the session is interrupted, run the same command again: the Lead resumes from `progress.md`, re-spawns the three teammates (agent teams do not survive `/resume`), and continues each in-progress task on its existing branch.

## Troubleshooting

- **Agent Teams error**: start Claude Code with `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1`.
- **"rebase required onto latest base"**: the base moved while the task was in review. The developer rebases, re-runs tests and resubmits; nothing to do.
- **No worktrees and git seems stuck**: the Lead is mid-merge in the shared checkout; developers wait for it.
- **Jira ticket did not move**: check the status name against your workflow (see `jira-statuses` above) and the `acli` login.

## See also

- [squash-branch](../../git/squash-branch/README.md): consolidate the merged commits before opening a PR
- [post-push-review](../../review/post-push-review/SKILL.md): act on the PR review after you push
- [AGENTS.md](../../../AGENTS.md): development guide for this plugin
