#!/bin/bash
command -v jq >/dev/null 2>&1 || { echo '{"systemMessage": "gtools: jq is not installed, so the post-push review reminder is disabled"}'; exit 0; }
CMD=$(jq -r '.tool_input.command // empty')
# matches `git push`, also with known global options (`git -C dir push`) and `rtk git push`; ignores --dry-run
SQ="'"; DQ='"'
VAL="([^[:space:]${DQ}${SQ}]|${DQ}[^${DQ}]*${DQ}|${SQ}[^${SQ}]*${SQ})+"
GITRE="(^|[[:space:];&|(])([^[:space:]]*/)?git([[:space:]]+(-C|-c)[[:space:]]+${VAL}|[[:space:]]+--(git-dir|work-tree|namespace|exec-path)([=]|[[:space:]]+)${VAL}|[[:space:]]+--(no-pager|paginate|bare|no-optional-locks)|[[:space:]]+-[pP])*[[:space:]]+push([[:space:]]|$)"
if echo "$CMD" | grep -qE "$GITRE" && ! echo "$CMD" | grep -q -- '--dry-run'; then
  echo '{"systemMessage": "Run /gtools:post-push-review now", "hookSpecificOutput": {"hookEventName": "PostToolUse", "additionalContext": "A git push was made. Run /gtools:post-push-review now: wait for the automated PR review, fix any unresolved threads, commit and push again until clean."}}'
fi
exit 0
