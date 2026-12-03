---
name: list-unresolved-comments
description: >-
  List all unresolved review threads on a GitHub PR.
when_to_use: Use this skill whenever the user asks to see open review comments, unresolved threads, pending feedback, or wants to know what review items are left to address — even if they don't use the exact words "unresolved threads". Works on the current repo and PR automatically. Also use when the user wants to bulk-resolve threads after reviewing them. Supports an optional --outdated-only flag to show only threads that are both unresolved and outdated.
argument-hint: "--outdated-only"
arguments:
  - name: --outdated-only
    description: Show only threads that are both unresolved and outdated
    required: false
---

## GitHub Unresolved Review Threads

List all review threads with `isResolved: false` on the current repo's PR.

### Step 1 — Fetch the threads

Run the bundled script (it detects the repo and the PR of the current branch, and handles pagination):

```bash
${CLAUDE_PLUGIN_ROOT}/skills/review/list-unresolved-comments/src/threads.sh [--outdated-only] [PR_NUMBER]
```

It prints a JSON array; each item has `id`, `isOutdated`, `path`, `line`, `author`, `body`, `createdAt`. Pass `--outdated-only` when the user's request includes that flag. If it fails because `gh` cannot resolve the repo or PR (outside a repo, fork vs upstream, no PR on this branch), ask the user for the PR number or repo and retry.

### Step 2 — Display results

Present the threads in a clean table or list:

| Field | Source |
|---|---|
| # | index (1-based) |
| File | `path` |
| Line | `line` (or `"—"` if null) |
| Author | `author` |
| Comment | first 120 chars of `body` |
| Outdated | `isOutdated` (flag with ⚠️ if true) |

Lead with a summary line: **"X unresolved thread(s) on PR #N"**. With `--outdated-only`: **"X outdated+unresolved thread(s) on PR #N"**. If there are zero threads, say so clearly.

Keep the `id` values in context (do not show them in the table) — the user may ask to resolve threads in a follow-up.

### Notes

- Outdated threads (`isOutdated: true`) are still unresolved — include them but call them out.
- Do NOT resolve any threads unless the user explicitly asks.
