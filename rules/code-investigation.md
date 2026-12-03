---
requires: cymbal
---
## Code investigation: index tools before grep

Before a broad grep/find sweep, use `cymbal` for anything symbol-shaped:
- `cymbal investigate <Symbol>` overview (source, callers, impact); `cymbal trace` what it depends on; `cymbal impact` what depends on it.
- `cymbal search`, `show`, `refs`, `outline <file>`, `importers <path>` for targeted lookups; `cymbal changed` for what the current diff affects.
- Build the index once if missing: `cymbal index .`.

Fall back to grep/rg/find only for literal strings, config values or files the index skips.
