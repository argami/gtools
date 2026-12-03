#!/bin/bash
# Pre-commit review gate for Claude Code.
#   hook mode (default): reads a PreToolUse JSON payload on stdin; denies `git commit`
#                        unless an approval marker exists for the staged diff.
#   --approve:           records the approval marker for the currently staged diff.
# Both modes share marker_path(), so the hash can never drift between check and approval.

marker_path() {
  command -v sha256sum >/dev/null 2>&1 && HASHER="sha256sum" || HASHER="shasum -a 256"
  HASH=$( { printf '%s\n' "${CLAUDE_PROJECT_DIR:-$(pwd)}"; git diff --staged; } | $HASHER | cut -d' ' -f1)
  echo "/tmp/gtools-review-${HASH}"
}

if [ "$1" = "--approve" ]; then
  if git diff --staged --quiet 2>/dev/null; then
    echo "Nothing is staged: stage the changes you reviewed first (git add ...), then run --approve." >&2
    exit 1
  fi
  touch "$(marker_path)" && echo "Review approved for the staged diff."
  exit 0
fi

command -v jq >/dev/null 2>&1 || { echo '{"systemMessage": "gtools: jq is not installed, so the pre-commit review gate is disabled"}'; exit 0; }
CMD=$(jq -r '.tool_input.command // empty')
# matches `git commit`, also with known global options (`git -C dir commit`, `git -c k="a b" commit`, `--no-pager`) and `rtk git commit`
SQ="'"; DQ='"'
VAL="([^[:space:]${DQ}${SQ}]|${DQ}[^${DQ}]*${DQ}|${SQ}[^${SQ}]*${SQ})+"
GITRE="(^|[[:space:];&|(])([^[:space:]]*/)?git([[:space:]]+(-C|-c)[[:space:]]+${VAL}|[[:space:]]+--(git-dir|work-tree|namespace|exec-path)([=]|[[:space:]]+)${VAL}|[[:space:]]+--(no-pager|paginate|bare|no-optional-locks)|[[:space:]]+-[pP])*[[:space:]]+commit([[:space:]]|$)"
if echo "$CMD" | grep -qE "$GITRE"; then
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
  MARKER=$(marker_path)
  # approval is valid for 60 minutes for this exact staged diff (not consumed, so a commit that fails on
  # a git hook can be retried; once the commit lands the staged diff changes and the marker no longer matches)
  if [ -n "$(find "$MARKER" -mmin -60 2>/dev/null)" ]; then
    exit 0
  fi
  # deny via JSON on stdout; must exit 0 (with exit 2 Claude Code ignores stdout and reads stderr)
  echo '{"systemMessage": "Pre-commit review required: running /gtools:pre-commit-review", "hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": "Pre-commit review required", "additionalContext": "Run /gtools:pre-commit-review, fix all issues, then it will create the approval marker and retry the commit automatically. Stage files with a separate `git add` call first: commands that stage and commit together (`git add && git commit`, `git commit -a`, `git commit <path>`) cannot match the reviewed diff."}}'
  exit 0
fi
exit 0
