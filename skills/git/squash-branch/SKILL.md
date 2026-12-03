---
name: squash-branch
description: >-
  Squash all commits on the current branch into one, generating a rich commit
  message from the full history. Optionally updates the associated PR description.
  Always shows a plan and waits for explicit user approval before executing.
argument-hint: "--base [branch] --message [msg] --no-pr"
when_to_use: Use when consolidating multiple commits into one before merging a feature branch, with optional custom message and PR description update.
arguments:
  - name: --base
    description: "Base branch to calculate commits from (default: main)"
    required: false
  - name: --message
    description: "Fix the commit's first line; Claude fills the body automatically"
    required: false
  - name: --no-pr
    description: Skip PR description update even if a PR exists
    required: false
---

## Squash Branch

Consolidate all commits on the current branch (since diverging from a base branch) into a single commit with a detailed message. If a PR is associated, updates its description too. **Never mutates anything without explicit user approval.**

### Usage

```
/gtools:squash-branch [--base <branch>] [--message <msg>] [--no-pr]
```

| Parameter | Default | Description |
|---|---|---|
| `--base <branch>` | `main` | Base branch to calculate commits from |
| `--message <msg>` | _(auto-generated)_ | Fix the commit's first line; Claude fills the body |
| `--no-pr` | false | Skip PR description update even if a PR exists |

---

### Step 1 — Parse arguments

Read the arguments passed after `/gtools:squash-branch`:
- Extract `--base <value>` → `BASE_BRANCH` (default: `main`)
- Extract `--message <value>` → `FIXED_SUBJECT` (default: empty)
- Detect `--no-pr` flag → `SKIP_PR` (default: false)

---

### Step 2 — Detect current branch

```bash
git branch --show-current
```

Store as `CURRENT_BRANCH`. If the result is empty (detached HEAD), stop and inform the user.

If `CURRENT_BRANCH` equals `BASE_BRANCH`, stop: "You are already on the base branch. Nothing to squash."

---

### Step 3 — Verify the branch is on top of base, list commits

The squash resets to the tip of `BASE_BRANCH`, so the branch must already contain it.
Otherwise the squashed commit would carry `HEAD`'s older tree and appear to revert
whatever landed on `BASE_BRANCH` since the branch diverged.

```bash
git fetch origin <BASE_BRANCH>
```

If the fetch fails (offline, no `origin`, or a base that exists only locally), warn the user and set `BASE_REF=<BASE_BRANCH>`. Otherwise set `BASE_REF=origin/<BASE_BRANCH>` when local `<BASE_BRANCH>` is an ancestor of it (`git merge-base --is-ancestor <BASE_BRANCH> origin/<BASE_BRANCH>`); if local and origin have diverged, ask the user which to use. `BASE_REF` is used only in git commands; keep `<BASE_BRANCH>` (the bare name) for display, the commit message and `gh` calls.

Check that the branch contains the base tip:

```bash
git merge-base --is-ancestor <BASE_REF> HEAD
```

If this fails (non-zero exit), stop: "`<CURRENT_BRANCH>` is not based on the tip of `<BASE_BRANCH>`. Rebase first (for a stacked branch whose parent was squashed: `git rebase --onto <BASE_BRANCH> <old-parent-tip>`), then run this again." Do not continue.

Then list the commits to squash and set the reset point:

```bash
git log <BASE_REF>..HEAD --oneline
RESET_POINT=$(git rev-parse <BASE_REF>)
```

If the list is empty, stop: "No commits found between `<CURRENT_BRANCH>` and `<BASE_BRANCH>`. Nothing to squash."

Count the commits → `COMMIT_COUNT`.

---

### Step 4 — Read full commit messages

```bash
git log <BASE_REF>..HEAD --pretty=format:"%H%n%s%n%b%n---COMMIT_SEPARATOR---"
```

Store the output as `COMMIT_HISTORY`. This is the raw material for generating the new message.

---

### Step 5 — Detect commit convention

Read these files in the repo root (if they exist) looking for commit message format rules:
- `CLAUDE.md`
- `AGENTS.md`
- `.github/CONTRIBUTING.md`
- `CONTRIBUTING.md`

If no explicit instructions are found, infer the convention yourself from recent history (`git log --oneline -20`): Conventional Commits, a custom prefix, or plain sentences; if the signals are mixed, ask the user. Optional: if `TYPESAFE_API_KEY` is set, you may classify it with TypeSafe instead (this sends the last 20 commit subjects to api.typesafe.ai; its calibrated `confidence` gives a threshold for when to ask):

```bash
git log --oneline -20 | jq -Rs \
  '{"model":"jev-latest","state":.,"questions":{"convention":{"type":"choice","instructions":"What commit message convention does this repository use, based on these recent commit messages?","criteria":{"conventional":"Uses Conventional Commits prefixes: feat:, fix:, chore:, docs:, refactor:, test:, style:, etc.","custom-prefix":"Has consistent prefixes but not Conventional Commits (e.g. [WIP], ADD:, update:, custom emoji or tags)","plain":"No consistent prefix — plain imperative sentences or mixed free-form style"}}}}' | \
  curl -s -X POST https://api.typesafe.ai/v1/systemone \
    -H "Authorization: Bearer $TYPESAFE_API_KEY" \
    -H "Content-Type: application/json" \
    -d @- | tee /tmp/ts_convention_resp.json
CONVENTION=$(jq -r '.answers.convention.choice' /tmp/ts_convention_resp.json)
CONFIDENCE=$(jq '.answers.convention.confidence' /tmp/ts_convention_resp.json)
```

- `confidence` ≥ 0.7 → use `$CONVENTION` for the new commit message
- `confidence` < 0.7 (mixed signals) → ask the user which convention to follow before generating the message

Without a key (the default), or if the call fails, use your own inference from above.

---

### Step 6 — Check for associated PR (unless --no-pr)

If `SKIP_PR` is false:

```bash
gh pr view --json number,title,body --jq '{number: .number, title: .title, body: .body}'
```

If the command succeeds, store `PR_NUMBER`, `PR_TITLE`, `PR_BODY`. If it fails (no PR), set `HAS_PR=false` and skip PR steps silently.

---

### Step 7 — Generate the plan (NO execution yet)

Using `COMMIT_HISTORY` and the detected convention, synthesize:

**A) New squash commit message**
- If `FIXED_SUBJECT` was passed: use it as the first line verbatim
- Otherwise: write a concise first line (≤72 chars) following the detected convention that summarizes all the work
- Body: a detailed bullet list of what was done, grouped thematically when there are 4+ commits. Include enough detail to understand the change without reading the diff.

**B) Updated PR description** (only if `HAS_PR=true` and `SKIP_PR=false`)
- Preserve the existing structure of `PR_BODY`
- Expand or rewrite to reflect all the work captured in the commits
- Use markdown appropriate for GitHub

---

### Step 8 — Present plan and STOP

Display the full plan to the user in this format:

```
## Squash Plan

**Current branch:** <CURRENT_BRANCH>
**Base branch:** <BASE_BRANCH>
**Commits to squash:** <COMMIT_COUNT>

### Commits that will be consolidated:
<git log --oneline output>

### Proposed commit message:
```
<first line>

<body>
```

[### PR #<number> description update:  ← only if HAS_PR]
<new PR body>

---
Proceed with the squash? Reply **yes** to execute, **no** to cancel, or paste an edited commit message to use instead.
```

**STOP HERE. Do not run any git commands. Wait for the user's explicit response.**

---

### Step 9 — Handle user response

Classify the user's intent yourself: `proceed`, `cancel`, or `custom-message`. Treat ambiguous replies (e.g. "no wait, yes go ahead") carefully and ask again if unsure, because a mistaken "proceed" rewrites history. Optional: if `TYPESAFE_API_KEY` is set, you may use TypeSafe instead (this sends the user's reply to api.typesafe.ai):

```bash
USER_RESP='<user response verbatim>'
INTENT=$(jq -n --arg state "$USER_RESP" \
  '{"model":"jev-latest","state":$state,"questions":{"intent":{"type":"choice","instructions":"What does the user want to do after seeing the squash plan?","criteria":{"proceed":"Confirms or approves — wants to proceed with the squash as shown","cancel":"Rejects or cancels — does not want to squash","custom-message":"Provides a different or edited commit message, or asks to modify the plan"}}}}' | \
  curl -s -X POST https://api.typesafe.ai/v1/systemone \
    -H "Authorization: Bearer $TYPESAFE_API_KEY" \
    -H "Content-Type: application/json" \
    -d @- | jq -r '.answers.intent.choice')
```

Route based on the result:
- `proceed` → go to Step 10 with the generated message
- `cancel` → stop: "Cancelled. No changes were made."
- `custom-message` → use the user's text as the commit message in Step 10; if only a subject line, append the generated body; confirm: "Using your message. Proceeding..."

Without a key (the default), or if the call fails: clear "yes"/affirmative → proceed, "no"/rejection → cancel, anything else → custom message; when ambiguous, ask.

---

### Step 10 — Execute squash

```bash
git reset --soft <RESET_POINT>
```

The plan was explicitly approved by the user, so register that approval with the pre-commit hook first (separate Bash call, before the commit call):

```bash
${CLAUDE_PLUGIN_ROOT}/skills/review/pre-commit-review/src/before-commit.sh --approve
```

Then commit with the approved message. Pass the full message via a heredoc to preserve formatting:

```bash
git commit -m "$(cat <<'EOF'
<approved commit message>
EOF
)"
```

---

### Step 11 — Update PR description (if applicable)

Only if `HAS_PR=true` and `SKIP_PR=false`:

```bash
gh pr edit <PR_NUMBER> --body "$(cat <<'EOF'
<new PR description>
EOF
)"
```

---

### Step 12 — Report results

Display a summary:
- New commit hash: `git log -1 --format="%H %s"`
- "PR #<number> description updated" (if applicable)
- "Done. `<COMMIT_COUNT>` commits squashed into 1 on `<CURRENT_BRANCH>`."

---

### Safety Rules

- **Never run `git reset`, `git commit`, or `gh pr edit` before Step 9 approval.**
- **Never force-push.** This skill only modifies the local branch. The user pushes manually.
- If `git reset --soft` fails (e.g., merge conflicts in staging area), stop and report the error without attempting recovery.
- If the commit step fails (e.g., hooks rejecting the message), report the hook output and stop — do not retry or bypass hooks.
