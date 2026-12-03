---
name: post-push-review
description: Use this skill automatically right after a `git push` is made. Waits for the automated PR reviewer (a review app such as sandcastle, or optionally a GitHub Actions workflow) to review the pushed commit, then fixes every unresolved review thread, resolves the fixed ones, commits, and pushes again, up to 3 cycles, before asking the user how to proceed.
---

# Post-push Review

## Purpose

After pushing a branch, wait for the automated reviewer to review the pushed commit, read the unresolved review threads on the PR, fix them, and push again — without the user babysitting the review.

## Configuration (environment variables, all optional)

| Variable | Default | Meaning |
|:--|:--|:--|
| `GTOOLS_REVIEW_BOT` | `sandcastle` | Case-insensitive part of the reviewer's GitHub login (apps appear as `name[bot]`) |
| `GTOOLS_REVIEW_WORKFLOW` | _(unset)_ | Only if the reviewer is a GitHub Actions workflow instead of an app: its workflow name |

## Workflow

1. **Find the PR**: `gh pr view --json number --jq .number`. If the branch has no PR, stop and say so.
2. **Wait for the review of the pushed commit** (`SHA=$(git rev-parse HEAD)`):
   - **Reviewer is an app (default)**: wait for a review by the bot on exactly this commit. Prefer `gh event listen` (gh ≥ 2.105, github.com only, **preview: may be disabled for the account**) over sleeping in a loop:
     ```bash
     PR_URL=$(gh pr view --json url --jq .url)
     landed() { gh pr view --json reviews | jq -e --arg bot "${GTOOLS_REVIEW_BOT:-sandcastle}" --arg sha "$SHA" \
       '[.reviews[] | select((.author.login|ascii_downcase|contains($bot|ascii_downcase)) and .commit.oid==$sha)] | length > 0' >/dev/null; }
     until landed; do
       gh event listen --resource "$PR_URL" --event com.github.pull_request.review.submitted.v1 --timeout 2m
       rc=$?; { [ $rc -eq 0 ] || [ $rc -eq 8 ]; } || sleep 30   # 0 = event, 8 = timeout; anything else = listen unavailable → plain polling
       # always re-check state: events are not replayed, and the event may be another reviewer's
     done
     ```
     Stop the loop and ask the user if 10 minutes pass without the review landing. Events are not replayed, so always re-check the PR state after each wake-up, as above.
     The loop already degrades to polling every 30 seconds when `gh event listen` fails (older `gh`, GitHub Enterprise, or event subscriptions not enabled for the account, which is the case for the repo owner's account at the time of writing).
     If the app only leaves plain PR comments instead of a formal review, also accept a comment from the same login created after the push time (listen for `com.github.pull_request.review.submitted.v1` still wakes you for inline reviews; for plain comments rely on the fallback polling).
   - **Reviewer is a workflow** (`GTOOLS_REVIEW_WORKFLOW` set): find the run for this commit and watch it:
     ```
     gh run list --workflow="$GTOOLS_REVIEW_WORKFLOW" --commit "$SHA" --limit 1 --json databaseId
     gh run watch <run-id> --exit-status
     ```
     If no run shows up yet, retry every 10 seconds, up to 6 attempts.
   - If nothing arrives within the time limit, stop and ask the user whether to keep waiting or continue manually.
3. **Collect the issues**: fetch **all** unresolved review threads on the PR (bot and human) with `${CLAUDE_PLUGIN_ROOT}/skills/review/list-unresolved-comments/src/threads.sh`. Also read the bot's top-level review body if it has no inline threads.
4. **If there are issues** (counts as one cycle):
   1. Fix each one in the code.
   2. Resolve the threads you fixed, with `${CLAUDE_PLUGIN_ROOT}/skills/review/resolve-comments/src/resolve.sh <id>...`. Leave unresolved any thread you did not fix, and say why.
   3. Commit and push the fixes. This triggers a new review — go back to step 2.
5. **Stop after 3 cycles**, or when a thread cannot be fixed automatically (needs a decision, more context, or looks like a false positive):
   - List the open thread(s) and why they remain.
   - Ask the user how to proceed. Do not push further changes until they answer.
6. **If the review has no unresolved threads**: report success and stop.

## Notes

- This skill only reads and acts on PR reviews/threads via the `gh` CLI; it never modifies GitHub Actions workflow files or any CI configuration.
- Intended to run interactively inside an active Claude Code session, not as an unattended background process.
