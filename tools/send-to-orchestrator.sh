#!/bin/bash
# Send a message to the orchestrator tmux session.
#
# Usage: send-to-orchestrator.sh "Your message here"
#
# Used by cron jobs to dispatch work to the running orchestrator instead of
# spawning a fresh `claude --print` subprocess. This keeps the session reliable
# (one Telegram/channel poller), lets cron tasks use interactive context, and
# accumulates context in a single long-lived session.
#
# Convention: prefix cron messages with [CRON] so the orchestrator knows to
# dispatch them to a background subagent rather than answer conversationally.
#
# For [CRON] messages, this script auto-appends a structured learnings-logging
# instruction so the dispatched subagent writes a proper four-section entry via
# ~/tools/log-learning.sh. This enforces format at the message boundary —
# no per-cron-entry prompt engineering required.
#
# Configuration:
#   ORCHESTRATOR_SESSION — tmux session name (default: "orchestrator")
#   Override via env var or edit the default below.
#
# Exit codes:
#   0 — message delivered
#   1 — orchestrator session not running
#   2 — no message provided

set -euo pipefail

SESSION="${ORCHESTRATOR_SESSION:-orchestrator}"
MSG="$*"

if [ -z "$MSG" ]; then
  echo "usage: $(basename "$0") <message>" >&2
  exit 2
fi

if ! tmux has-session -t "$SESSION" 2>/dev/null; then
  echo "send-to-orchestrator: tmux session '$SESSION' not found" >&2
  echo "Start it with: tmux new-session -d -s $SESSION" >&2
  exit 1
fi

# If this is a [CRON] message, append the learnings-logging instruction so the
# dispatched subagent writes a properly structured entry. All four flags are
# REQUIRED by log-learning.sh's strict mode — use 'None' for empty sections.
case "$MSG" in
  "[CRON]"*)
    MSG="${MSG}

---
After completing the skill, log a learnings entry using the STRICT flag-based invocation (all four flags are mandatory):

  ~/tools/log-learning.sh <skill-name> \\
    --result <success|partial|failed> \\
    --issues '<concrete friction this run, or None>' \\
    --suggestions '<specific actionable fixes, or None>' \\
    --notes '<one-paragraph summary of what ran and what was produced>'

Use the skill's frontmatter name (e.g. inbox-triage, weekly-improve). Use 'None' for empty Issues/Suggestions. Notes must be a single paragraph describing what ran."
    ;;
esac

# Log the send for observability. Useful when diagnosing missed/stuck crons.
LOG="${HOME}/logs/send-to-orchestrator.log"
mkdir -p "$(dirname "$LOG")"
printf '[%s] -> %s\n' "$(date -Iseconds)" "$MSG" >> "$LOG"

# Send the message. Using literal mode (-l) to avoid key-name interpretation
# (e.g. if the message contains a word like "Enter" or "C-c"). Then press Enter
# separately to submit.
tmux send-keys -t "$SESSION" -l "$MSG"
tmux send-keys -t "$SESSION" Enter
