# Cron Registry

**Single source of truth for all scheduled jobs.**

## Workflow

Edit this file. Run `~/tools/cron-sync.sh --apply` to apply changes to crontab. Never edit crontab directly.

The `## Entries` table below is the authoritative list. `cron-sync.sh` reads it, compares to the current crontab, and adds any missing entries. Existing crontab lines are never removed or modified.

## Columns

| Column | Description |
|--------|-------------|
| Schedule | Standard cron expression (`*/5 * * * *`, `0 20 * * *`, etc.) |
| Script/Command | Full path to script or command to run |
| Purpose | Human-readable description of what this job does |
| Log Path | Where stdout/stderr goes. Use `(orchestrator session log)` for jobs delivered via `send-to-orchestrator.sh` |
| Owner Skill | Which skill or system component owns this job |

## Entries

| Schedule | Script/Command | Purpose | Log Path | Owner Skill |
|----------|----------------|---------|----------|-------------|
| `*/2 * * * *` | `$HOME/tools/watchdog.sh` | Orchestrator session watchdog — detect stuck/crashed states | `$HOME/logs/watchdog.log` | system |
| `0 20 * * *` | `$HOME/tools/send-to-orchestrator.sh "[CRON] Run the inbox-triage skill (~/.claude/skills/inbox-triage/SKILL.md) via the assistant agent in the background. When done, telegram a brief summary of how many emails were labeled."` | Nightly inbox triage (8pm) | (orchestrator session log) | inbox-triage |
| `0 21 * * 0` | `$HOME/tools/send-to-orchestrator.sh "[CRON] Run the weekly-improve skill (~/.claude/skills/weekly-improve/SKILL.md) via the assistant agent in the background. Read last 7 days of learnings from ~/data/agent-learnings/, draft proposals, write to ~/data/agent-improvements/, notify me, and create a review task. Stay silent unless the skill itself fails."` | Weekly agent improvement loop (Sunday 9pm) | (orchestrator session log) | weekly-improve |

## Disabled Entries

| Schedule | Script/Command | Purpose | Disabled Reason |
|----------|----------------|---------|-----------------|
| `# Example disabled entry` | `# $HOME/tools/some-script.sh` | Example of a disabled entry | Comment out the schedule to disable |

## Notes

- Prefix disabled entries with `#` in the Schedule column — `cron-sync.sh` skips commented rows
- The `send-to-orchestrator.sh` script auto-appends learnings-logging instructions to `[CRON]` messages
- For jobs that write their own logs, specify the full path in the Log Path column
- For jobs delivered via the orchestrator session, use `(orchestrator session log)` — no file redirection
