# Implementation Plan

**Project**: notes-api
**Source requirements**: `docs/prd.md`

> This is the format `/clavix:plan` generates, trimmed down. Copy it, replace the
> tasks, then run `/gtools:team-lead path/to/tasks.md`.

## Technical Context & Standards

*Detected Stack & Patterns*
- **Framework**: Node 20, Express, PostgreSQL.
- **Conventions**: `npm test` (vitest), `npm run lint` (eslint); one logical change per commit.
- **Working-tree constraint**: none.

---

## Phase 1: Foundation

- [ ] **Create the notes table** (ref: PRD: data model)
  Task ID: phase-1-database-01
  ticket-id: NOTES-101
  > **Implementation**: Create `migrations/001_notes.sql`; modify `tests/db/notes.test.ts`.
  > **Details**: Create `notes(id, title, body, created_at)` with a unique index on `id` and an index on `created_at`. Test: `npm test -- db` must pass green.

- [ ] **Add the notes repository** (ref: PRD: data access)
  Task ID: phase-1-repository-02
  ticket-id: NOTES-102
  > **Implementation**: Create `src/notes/repository.ts`; modify `tests/notes/repository.test.ts`.
  > **Details**: Implement `create`, `get`, `list` and `delete`, each with a unit test. Depends on `phase-1-database-01`. Test: `npm test -- notes/repository` must pass green.

- [ ] **Add request validation helpers** (ref: PRD: input rules)
  Task ID: phase-1-validation-03
  ticket-id: NOTES-103
  > **Implementation**: Create `src/notes/validation.ts`; modify `tests/notes/validation.test.ts`.
  > **Details**: `validateNoteInput` requires a title (max 200 chars), body optional; return readable error messages, never throw. Independent of the database tasks. Test: `npm test -- notes/validation` must pass green.

## Phase 2: Features

- [ ] **Expose the REST endpoints** (ref: PRD: API)
  Task ID: phase-2-api-01
  ticket-id: NOTES-104
  > **Implementation**: Create `src/notes/routes.ts`; modify `tests/notes/api.test.ts`.
  > **Details**: `GET /notes`, `GET /notes/:id`, `POST /notes`, `DELETE /notes/:id`; use `validateNoteInput` and return 400 with its messages. Test: `npm test -- notes/api` must pass green.

- [ ] **Paginate `GET /notes`** (ref: PRD: listing)
  Task ID: phase-2-pagination-02
  > **Implementation**: Modify `src/notes/repository.ts` and `tests/notes/pagination.test.ts`.
  > **Details**: Support `?limit=` and `?cursor=`; default limit 20, max 100. Test: `npm test -- notes/pagination` must pass green.

## Phase 3: Verification

- [ ] **Run the full suite and lint**
  Task ID: phase-3-verification-01
  > **Implementation**: Execute, without editing, `npm test` and `npm run lint`.
  > **Details**: Both must be green before the plan is considered done.
