#!/bin/bash
# SessionStart hook: injects the opt-in rules from rules/*.md as session context.
# Enable with GTOOLS_RULES="plan-mode,language" (or "all"), or the plugin's `rules` option. Default: none.
ROOT=${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}
WANT=${GTOOLS_RULES:-${CLAUDE_PLUGIN_OPTION_RULES:-}}
[ -n "$WANT" ] || exit 0
command -v jq >/dev/null 2>&1 || { echo '{"systemMessage":"gtools: jq is not installed, so the rules are not loaded"}'; exit 0; }

CTX=""; MISSING=""; UNKNOWN=""
if [ "$WANT" = all ]; then WANT=$(cd "$ROOT/rules" && ls ./*.md | sed 's|^\./||;s|\.md$||' | paste -sd, -); fi
IFS=, read -ra NAMES <<<"$WANT"
for n in "${NAMES[@]}"; do
  n=$(echo "$n" | tr -d '[:space:]'); [ -n "$n" ] || continue
  f="$ROOT/rules/$n.md"
  [ -f "$f" ] || { UNKNOWN="$UNKNOWN $n"; continue; }
  req=$(sed -n '2,/^---$/{s/^requires:[[:space:]]*//p;}' "$f" | head -1)
  if [ -n "$req" ] && ! command -v "$req" >/dev/null 2>&1; then MISSING="$MISSING $req"; continue; fi
  CTX="$CTX
$(awk 'c>=2{print} /^---$/{c++}' "$f")"
done
MSG=""
[ -z "$MISSING" ] || MSG="gtools: rules skipped, missing tools:$MISSING (run scripts/setup.sh in the plugin directory)."
[ -z "$UNKNOWN" ] || MSG="$MSG gtools: unknown rules:$UNKNOWN."
jq -n --arg c "$CTX" --arg m "$MSG" '({hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:$c}}) + (if $m=="" then {} else {systemMessage:$m} end)'
