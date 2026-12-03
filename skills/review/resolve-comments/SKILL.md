---
name: resolve-comments
description: >-
  Bulk resolve unresolved review threads on a GitHub PR. Use this skill when
  the user asks to resolve, mark as resolved, or close review threads, comments,
  or feedback. Works on the current repo and PR automatically. Supports optional
  --outdated-only flag to resolve only outdated threads instead of all unresolved
  ones.
when_to_use: When the user says "resolve threads", "mark as resolved", "close review comments", or "resolve outdated comments".
argument-hint: "--outdated-only"
arguments:
  - name: --outdated-only
    description: Resolve only threads that are both unresolved and outdated
    required: false
---

## GitHub Resolve Review Threads

Bulk resolve unresolved review threads using the `resolveReviewThread` GraphQL mutation.

### Step 1 — Get the thread IDs

Use the list script (see `/gtools:list-unresolved-comments`); pass `--outdated-only` if requested, and extract the IDs:

```bash
${CLAUDE_PLUGIN_ROOT}/skills/review/list-unresolved-comments/src/threads.sh [--outdated-only] | jq -r '.[].id'
```

If the user named specific threads, or you just fixed some in code (e.g. from `/gtools:post-push-review`), use only those IDs.

### Step 2 — Resolve them

```bash
${CLAUDE_PLUGIN_ROOT}/skills/review/resolve-comments/src/resolve.sh <thread-id>...
```

It prints `ok <id>` or `fail <id>: <error>` per thread and a final `resolved X of Y`.

### Step 3 — Report results

- **"Resolved X thread(s) on PR #N"** (all succeeded)
- **"Resolved X of Y thread(s) on PR #N"** (some failed; list the failing IDs and errors)
- **"No threads to resolve on PR #N"** (zero IDs)

With `--outdated-only`: **"Resolved X outdated thread(s) on PR #N"**.

### Notes

- Do NOT resolve threads unless the user explicitly asks (`/gtools:list-unresolved-comments` shows them first for this purpose) or a skill that fixed them in code asks for it.
- Authentication must have write access to the PR's repo.
