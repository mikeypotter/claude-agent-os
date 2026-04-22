#!/bin/bash
# Logs a structured skill execution result to ~/data/agent-learnings/<skill>.md
#
# Usage:
#   log-learning.sh <skill-name> --result <success|partial|failed> \
#     --issues "<text or None>" \
#     --suggestions "<text or None>" \
#     --notes "<one-paragraph summary>"
#
# All four flags are REQUIRED. Missing any one causes a non-zero exit
# and nothing is written. This enforces the format that weekly-improve
# depends on (so it can cluster recurring issues across skills).
#
# Exit codes:
#   0 — entry written
#   1 — missing skill name
#   2 — missing one or more required flags
#   3 — invalid --result value

set -euo pipefail

SKILL="${1:-}"
if [ -z "$SKILL" ]; then
    echo "log-learning.sh: skill name required" >&2
    echo "usage: log-learning.sh <skill-name> --result <s|p|f> --issues <t> --suggestions <t> --notes <t>" >&2
    exit 1
fi
shift

FILE="$HOME/data/agent-learnings/${SKILL}.md"
DATE=$(date +"%Y-%m-%d %H:%M")

# --- Flag parsing ---
RESULT=""
ISSUES=""
SUGGESTIONS=""
NOTES=""

while [ $# -gt 0 ]; do
    case "$1" in
        --result)      RESULT="$2"; shift 2 ;;
        --issues)      ISSUES="$2"; shift 2 ;;
        --suggestions) SUGGESTIONS="$2"; shift 2 ;;
        --notes)       NOTES="$2"; shift 2 ;;
        *)
            echo "log-learning.sh: unknown argument '$1'" >&2
            exit 2
            ;;
    esac
done

# --- All four flags required ---
MISSING=()
[ -z "$RESULT" ] && MISSING+=("--result")
[ -z "$ISSUES" ] && MISSING+=("--issues")
[ -z "$SUGGESTIONS" ] && MISSING+=("--suggestions")
[ -z "$NOTES" ] && MISSING+=("--notes")
if [ ${#MISSING[@]} -gt 0 ]; then
    echo "log-learning.sh: missing required flags: ${MISSING[*]}" >&2
    echo "All four flags must be provided. Use 'None' for empty sections." >&2
    exit 2
fi

case "$RESULT" in
    success|partial|failed) ;;
    *)
        echo "log-learning.sh: --result must be 'success', 'partial', or 'failed' (got '$RESULT')" >&2
        exit 3
        ;;
esac

ENTRY="## ${DATE}
**Result:** ${RESULT}
**Issues:** ${ISSUES}
**Suggestions:** ${SUGGESTIONS}
**Notes:** ${NOTES}
"

# --- Ensure target file exists with frontmatter ---
mkdir -p "$(dirname "$FILE")"
if [ ! -f "$FILE" ]; then
    cat > "$FILE" << HEADER
---
name: ${SKILL} learnings
description: Run logs for the ${SKILL} skill — results, issues, and notes from each execution
type: learnings
---

# ${SKILL} — Run Log

HEADER
fi

# --- Append ---
printf '%s\n' "$ENTRY" >> "$FILE"

echo "Logged to ${FILE}"
