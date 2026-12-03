# Implementation Plan: Notes API

A small example for `/gtools:team-lead`. Copy it, replace the specs and test
commands with your own, then run:

```text
/gtools:team-lead path/to/tasks.md
```

How `team-lead` reads this file:

- Each `### Task N: ...` header is a task; its ID is derived from the header
  (`task-1`, `task-2`, ...).
- **Spec** is copied verbatim to the developer. Put acceptance criteria and the
  exact test command in it: the developer must paste that command's output.
- **Owner** (optional) pins a task to `Developer-A` or `Developer-B`; without it
  tasks are split evenly.
- **Depends on** (optional) blocks the task until those tasks are approved and merged.
  Tasks with no unmet dependency run in parallel, one per developer.
- **ticket-id** (optional) enables Jira updates for that task (needs the `acli` CLI).
- A `jira-statuses:` line (optional, anywhere in the file) renames the Jira statuses
  used for transitions. The defaults are "In Progress", "In Review" and "Done"; any
  name you set must match your Jira workflow exactly, or the transition fails (it is
  only logged) and the ticket does not move. Example: `jira-statuses: in-progress=Doing, in-review=Code Review, done=Closed`
- Coding standards and testing conventions are taken from this file and from your
  project's `CLAUDE.md` / `AGENTS.md`. If neither states them, `team-lead` asks you.

## Phase 1 — Foundation (two independent tracks)

Developer-A builds the data layer while Developer-B builds the HTTP helpers, at the same time.

### Task 1: Create the notes table
**Owner**: Developer-A
**ticket-id**: NOTES-101
**Spec**:
- Add a migration creating `notes(id, title, body, created_at)`.
- Add a unique index on `id` and a regular index on `created_at`.
- Test: `npm test -- db` must pass green.

### Task 2: Add the notes repository
**Owner**: Developer-A
**Depends on**: Task 1
**ticket-id**: NOTES-102
**Spec**:
- Implement `create`, `get`, `list` and `delete` in `src/notes/repository.ts`.
- Cover each function with a unit test.
- Test: `npm test -- notes/repository` must pass green.

### Task 3: Request validation helpers
**Owner**: Developer-B
**ticket-id**: NOTES-103
**Spec**:
- Add `validateNoteInput` in `src/notes/validation.ts` (title required, max 200 chars; body optional).
- Return a list of readable error messages, never throw.
- Test: `npm test -- notes/validation` must pass green.

## Phase 2 — Features

### Task 4: REST endpoints
**Owner**: Developer-B
**Depends on**: Task 2, Task 3
**ticket-id**: NOTES-104
**Spec**:
- `GET /notes`, `GET /notes/:id`, `POST /notes`, `DELETE /notes/:id`.
- Use `validateNoteInput`; return 400 with the error messages on bad input.
- Test: `npm test -- notes/api` must pass green.

### Task 5: Pagination for `GET /notes`
**Owner**: Developer-A
**Depends on**: Task 2
**Spec**:
- Support `?limit=` and `?cursor=`; default limit 20, max 100.
- Test: `npm test -- notes/pagination` must pass green.

## Phase 3 — Wrap-up

### Task 6: Document the API
**Depends on**: Task 4, Task 5
**Spec**:
- Add an "API" section to `README.md` with one example request per endpoint.
- Test: `npm run lint` must pass green.
