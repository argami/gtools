#!/bin/bash
# Resolve review threads by node ID. Usage: resolve.sh THREAD_ID...
# Prints one line per thread ("ok <id>" / "fail <id>: <error>") and a final summary.
# Exit status is non-zero if any thread failed.
set -u
command -v jq >/dev/null 2>&1 || { echo 'jq is required' >&2; exit 2; }
[ "$#" -gt 0 ] || { echo 'usage: resolve.sh THREAD_ID...' >&2; exit 2; }
ok=0; failed=0
for id in "$@"; do
  if out=$(gh api graphql -F threadId="$id" -f query='
mutation($threadId: ID!) {
  resolveReviewThread(input: { threadId: $threadId }) { thread { id isResolved } }
}' 2>&1) && [ "$(echo "$out" | jq -r '.data.resolveReviewThread.thread.isResolved')" = "true" ]; then
    echo "ok $id"; ok=$((ok + 1))
  else
    echo "fail $id: $(echo "$out" | head -c 300)"; failed=$((failed + 1))
  fi
done
echo "resolved $ok of $((ok + failed))"
[ "$failed" -eq 0 ]
