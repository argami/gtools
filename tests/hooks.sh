#!/bin/bash
# Smoke tests for the commit and push hooks. Run: bash tests/hooks.sh
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
BEFORE="bash $ROOT/skills/review/pre-commit-review/src/before-commit.sh"
AFTER="bash $ROOT/skills/review/post-push-review/src/after-push.sh"
fail=0
command -v jq >/dev/null || { echo 'jq is required'; exit 1; }
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1 (expected '$2', got '$3')"; fail=1; fi; }
payload() { jq -n --arg c "$1" --arg d "$PWD" '{cwd:$d, tool_input:{command:$c}}'; }
# no output from a hook means "allow" / "no reminder"
decision() { out=$(payload "$1" | $BEFORE); [ -z "$out" ] && echo allow || echo "$out" | jq -r '.hookSpecificOutput.permissionDecision'; }
has_context() { out=$(payload "$1" | $AFTER); [ -n "$out" ] && echo yes || echo no; }

TMP=$(mktemp -d); R2=$(mktemp -d); trap 'rm -rf "$TMP" "$R2"' EXIT
cd "$TMP" && git init -q && git config user.email t@t && git config user.name t
export CLAUDE_PROJECT_DIR="$TMP"
echo a > f && git add f

check "commit without marker is denied"      deny  "$(decision 'git commit -m x')"
check "git -C dir commit is denied"          deny  "$(decision 'git -C . commit -m x')"
check "rtk git commit is denied"             deny  "$(decision 'rtk git commit -m x')"
check "git --no-pager log --grep commit is allowed" allow "$(decision 'git --no-pager log --grep commit')"
check "quoted -c value with spaces is denied" deny  "$(decision 'git -c user.name="A B" commit -m x')"
check "absolute-path git commit is denied"  deny  "$(decision '/usr/bin/git commit -m x')"
check "space-separated --git-dir is denied"  deny  "$(decision 'git --git-dir /x/.git commit -m x')"
check "git --no-pager commit is denied"   deny  "$(decision 'git --no-pager commit -m x')"
check "non-commit git command is allowed"    allow "$(decision 'git status')"
check "'commit' as an argument is allowed"   allow "$(decision 'git log --grep commit')"
payload 'git commit -m x' | $BEFORE >/dev/null; check "hook exits 0 on deny" 0 "${PIPESTATUS[1]}"

EMPTY=$(mktemp -d); (cd "$EMPTY" && git init -q && $BEFORE --approve >/dev/null 2>&1); rc=$?; rm -rf "$EMPTY"
check "--approve refuses an empty stage" 1 "$rc"
$BEFORE --approve >/dev/null
check "commit with marker is allowed"        allow "$(decision 'git commit -m x')"
check "marker survives a failed commit (retry ok)" allow "$(decision 'git commit -m x')"
$BEFORE --approve >/dev/null; echo b > g && git add g
check "marker is bound to the staged diff"   deny  "$(decision 'git commit -m x')"

# commits that run in another directory/worktree than the hook's cwd
(cd "$R2" && git init -q && echo z > z && git add z)
check "git -C <other repo> commit is denied"  deny  "$(decision "git -C $R2 commit -m x")"
check "cd <other repo> && commit is denied"   deny  "$(decision "cd $R2 && git commit -m x")"
$BEFORE --approve "$R2" >/dev/null
check "--approve <dir> allows git -C <dir>"   allow "$(decision "git -C $R2 commit -m x")"
check "--approve <dir> allows cd <dir> &&"    allow "$(decision "cd $R2 && git commit -m x")"
check "approving <dir> does not cover cwd"    deny  "$(decision 'git commit -m x')"
# fail closed: unparsable directories and look-alike text must not let a commit through
check "commit -C <sha> (reuse message) denied" deny  "$(decision 'git commit -C HEAD')"
check "'cd x' inside the message is ignored"   deny  "$(decision 'git commit -m "run cd build first"')"
check "'-C x' inside the message is ignored"   deny  "$(decision 'git commit -m "fix -C bar"')"
check "unresolvable -C path falls back to cwd" deny  "$(decision 'git -C ~/no/such/dir commit -m x')"
check "path with spaces falls back to cwd"     deny  "$(decision 'git -C "/no such/dir" commit -m x')"
check "last cd wins (cd a && cd <repo>)"       allow "$(decision "cd /nonexistent && cd $R2 && git commit -m x")"

check "git push triggers post-push reminder" yes "$(has_context 'git push origin main')"
check "git -C dir push triggers reminder"    yes "$(has_context 'git -C . push')"
check "git push --dry-run does not trigger reminder" no "$(has_context 'git push --dry-run')"
check "git --no-pager log --grep push no reminder" no "$(has_context 'git --no-pager log --grep push')"
check "git pull does not trigger reminder"   no  "$(has_context 'git pull')"

SS="bash $ROOT/scripts/session-start.sh"
check "rules: nothing loaded by default"  0 "$(env -u GTOOLS_RULES $SS | wc -c | tr -d ' ')"
check "rules: language rule is injected"  yes "$(GTOOLS_RULES=language $SS | jq -r '.hookSpecificOutput.additionalContext' | grep -q 'always English' && echo yes || echo no)"
check "rules: unknown name is reported"   yes "$(GTOOLS_RULES=nope $SS | jq -r '.systemMessage' | grep -q 'unknown rules' && echo yes || echo no)"

exit $fail
