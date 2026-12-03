#!/bin/bash
# Pre-commit review gate for Claude Code.
#   hook mode (default): reads a PreToolUse JSON payload on stdin; denies `git commit`
#                        unless an approval marker exists for the staged diff of the
#                        repository the commit will run in.
#   --approve [dir]:     records the approval marker for the staged diff of <dir> (default: cwd).
# Both modes share marker_path(), so the hash can never drift between check and approval.
# The hook runs in the session's directory, not necessarily where the commit runs (git -C,
# `cd dir && git commit`, linked worktrees), so the target directory is read from the command.

marker_path() {  # $1 = directory inside the repository
  local top
  top=$(git -C "$1" rev-parse --show-toplevel 2>/dev/null) || return 1
  command -v sha256sum >/dev/null 2>&1 && HASHER="sha256sum" || HASHER="shasum -a 256"
  echo "/tmp/gtools-review-$( { printf '%s\n' "$top"; git -C "$top" diff --staged; } | $HASHER | cut -d' ' -f1)"
}

if [ "$1" = "--approve" ]; then
  DIR=${2:-$PWD}
  if ! git -C "$DIR" rev-parse --show-toplevel >/dev/null 2>&1; then
    echo "Not a git repository: $DIR" >&2; exit 1
  fi
  if git -C "$DIR" diff --staged --quiet 2>/dev/null; then
    echo "Nothing is staged in $DIR: stage the changes you reviewed first (git add ...), then run --approve." >&2
    exit 1
  fi
  touch "$(marker_path "$DIR")" && echo "Review approved for the staged diff in $DIR."
  exit 0
fi

command -v jq >/dev/null 2>&1 || { echo '{"systemMessage": "gtools: jq is not installed, so the pre-commit review gate is disabled"}'; exit 0; }
INPUT=$(cat)
CMD=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty')
PAYLOAD_CWD=$(printf '%s' "$INPUT" | jq -r '.cwd // empty')
# matches `git commit`, also with known global options (`git -C dir commit`, `git -c k="a b" commit`, `--no-pager`) and `rtk git commit`
SQ="'"; DQ='"'
VAL="([^[:space:]${DQ}${SQ}]|${DQ}[^${DQ}]*${DQ}|${SQ}[^${SQ}]*${SQ})+"
GITRE="(^|[[:space:];&|(])([^[:space:]]*/)?git([[:space:]]+(-C|-c)[[:space:]]+${VAL}|[[:space:]]+--(git-dir|work-tree|namespace|exec-path)([=]|[[:space:]]+)${VAL}|[[:space:]]+--(no-pager|paginate|bare|no-optional-locks)|[[:space:]]+-[pP])*[[:space:]]+commit([[:space:]]|$)"
if echo "$CMD" | grep -qE "$GITRE"; then
  # Directory the commit runs in, read only from the text before `commit` (so message text and `commit -C <sha>`
  # are ignored): the last `cd <dir>`, then a `git -C <dir>` relative to it. Paths with spaces, `$VAR` or
  # `$(...)` are not parsed; anything that does not resolve to a repository falls back to the hook's cwd, so
  # the gate fails closed (it may deny and ask for --approve <dir>) instead of letting the commit through.
  PRE="${CMD%% commit*}"
  expand() { case "$1" in \~|\~/*) echo "$HOME${1#\~}" ;; *) echo "$1" ;; esac; }
  resolve() { case "$2" in /*) echo "$2" ;; *) echo "$1/$2" ;; esac; }   # $1 = base dir, $2 = path
  BASE=${PAYLOAD_CWD:-$PWD}
  DIR=$BASE
  CDDIR=$(printf '%s' "$PRE" | grep -oE '(^|[[:space:];&|])cd[[:space:]]+[^[:space:];&|]+' | tail -1 | awk '{print $NF}' | tr -d "\"'")
  [ -z "$CDDIR" ] || DIR=$(resolve "$DIR" "$(expand "$CDDIR")")
  CDIR=$(printf '%s' "$PRE" | grep -oE '(^|[[:space:]])-C[[:space:]]+[^[:space:]]+' | tail -1 | awk '{print $2}' | tr -d "\"'")
  [ -z "$CDIR" ] || DIR=$(resolve "$DIR" "$(expand "$CDIR")")
  git -C "$DIR" rev-parse --show-toplevel >/dev/null 2>&1 || DIR=$BASE
  MARKER=$(marker_path "$DIR") || exit 0   # not a git repository: nothing to gate
  # approval is valid for 60 minutes for this exact staged diff (not consumed, so a commit that fails on
  # a git hook can be retried; once the commit lands the staged diff changes and the marker no longer matches)
  if [ -n "$(find "$MARKER" -mmin -60 2>/dev/null)" ]; then
    exit 0
  fi
  # deny via JSON on stdout; must exit 0 (with exit 2 Claude Code ignores stdout and reads stderr)
  echo '{"systemMessage": "Pre-commit review required: running /gtools:pre-commit-review", "hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": "Pre-commit review required", "additionalContext": "Run /gtools:pre-commit-review, fix all issues, then it will create the approval marker and retry the commit automatically. Stage files with a separate `git add` call first: commands that stage and commit together (`git add && git commit`, `git commit -a`, `git commit <path>`) cannot match the reviewed diff. If the commit runs in another directory or worktree, use `git -C <dir> commit` and `--approve <dir>`."}}'
  exit 0
fi
exit 0
