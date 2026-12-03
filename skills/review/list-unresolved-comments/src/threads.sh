#!/bin/bash
# Print the unresolved review threads of a PR as a JSON array.
# Usage: threads.sh [--outdated-only] [PR_NUMBER]   (PR defaults to the current branch's PR)
# Each item: id, isOutdated, path, line, author, body, createdAt (first comment of the thread).
set -euo pipefail

FILTER='.isResolved == false'
PR=""
for a in "$@"; do
  case "$a" in
    --outdated-only) FILTER='.isResolved == false and .isOutdated == true' ;;
    --*) echo "unknown flag: $a" >&2; exit 2 ;;
    *) PR="$a" ;;
  esac
done
[ -n "$PR" ] || PR=$(gh pr view --json number --jq '.number')
case "$PR" in ''|*[!0-9]*) echo "PR number must be numeric, got: $PR" >&2; exit 2 ;; esac

# {owner}/{repo} are filled in by gh from the current repository.
gh api graphql --paginate \
  -F owner='{owner}' -F repo='{repo}' -F number="$PR" \
  -f query='
query($owner: String!, $repo: String!, $number: Int!, $endCursor: String) {
  repository(owner: $owner, name: $repo) {
    pullRequest(number: $number) {
      reviewThreads(first: 100, after: $endCursor) {
        pageInfo { hasNextPage endCursor }
        nodes {
          id isResolved isOutdated path line
          comments(first: 1) { nodes { body author { login } createdAt } }
        }
      }
    }
  }
}' | jq -s "[.[].data.repository.pullRequest.reviewThreads.nodes[]
  | select($FILTER)
  | {id, isOutdated, path, line,
     author: .comments.nodes[0].author.login,
     body: .comments.nodes[0].body,
     createdAt: .comments.nodes[0].createdAt}]"
