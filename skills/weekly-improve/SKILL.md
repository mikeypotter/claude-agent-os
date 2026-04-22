---
name: weekly-improve
description: Weekly self-improvement loop. Reads last 7 days of skill learnings logs, identifies recurring failures and friction, drafts specific proposed edits to skill/agent files, emails a summary, and creates a task to review.
disable-model-invocation: false
---

# Weekly Improve

A weekly self-improvement loop for your agent stack. Reads the structured learnings that each skill writes after every run, finds recurring issues, and proposes concrete wording changes to the skill/agent files that would fix them.

Runs automatically via cron (suggested: Sunday evenings). Takes 2–5 minutes.

## Principles

- **Specific, not vague.** Every proposal must include the exact old text, the exact new text, and the file path. "Make it more robust" is not a proposal. "In inbox-triage/SKILL.md line 42, change X to Y because three runs this week hit the ambiguity" is a proposal.
- **Recurring > one-off.** Issues seen 2+ times in the last 7 days get prioritized. Single-run issues are noted but not proposed unless high-severity (wrong recipient, data loss).
- **You apply, not the agent.** This skill never edits skill/agent files. It only writes a proposals document. You review and say "apply the weekly-improve proposals from <date>" to action them.

## Inputs

Reads:
- `~/data/agent-learnings/*.md` — one file per skill, structured entries per run
- `~/.claude/skills/*/SKILL.md` — current skill definitions (for drafting replacement text)
- `~/.claude/agents/*.md` — agent definitions

## Steps

### 1. Gather learnings from the last 7 days

For each file in `~/data/agent-learnings/*.md`:
- Parse entries (each starts with `## YYYY-MM-DD HH:MM` header)
- Keep entries with timestamps within the last 7 days
- Record: skill name, status (success/partial/failed), issues, suggestions, notes

If zero entries across all files, exit early — write a short proposals doc saying "no learnings logged this week" and notify the user.

### 1b. Scan for agents missing the Learnings Logging section

Every executor agent (anything in `~/.claude/agents/` except the orchestrator) must contain a `## Learnings Logging` heading. Missing agents will never emit learnings — weekly-improve will be blind to their skill runs.

```bash
for f in ~/.claude/agents/*.md; do
  [ "$(basename "$f")" = "orchestrator.md" ] && continue
  grep -q "^## Learnings Logging" "$f" || echo "MISSING: $f"
done
```

For each missing agent, add a severity-2 proposal to add the Learnings Logging block.

### 2. Group and weight issues

For each skill:
- Count total runs, successes, partials, failures
- Cluster similar issues (same error message, same path, same friction point)
- Weight: `count × severity`
  - severity=3: failures involving data loss, wrong recipient, credential exposure, incorrect output
  - severity=2: partial failures, wrong output, repeated retries
  - severity=1: minor friction, slow paths, verbose output
- Sort proposals by weight descending

### 3. Draft proposals

For each clustered issue with weight ≥ 2 (or any severity-3 issue):
- Read the current SKILL.md (or agent file) that owns the skill
- Identify the exact section/line that causes the issue
- Draft a replacement: `OLD:` block and `NEW:` block, both verbatim
- Write a one-line rationale citing the specific learnings entries (cite dates)

### 4. Write the proposals document

Path: `~/data/agent-improvements/YYYY-MM-DD-proposals.md` (today's date)

Format:

```markdown
---
name: weekly-improve proposals
date: YYYY-MM-DD
type: proposals
---

# Weekly Improve — YYYY-MM-DD

Learnings window: {start_date} → {end_date}
Skills with logs: N ({list})
Total runs: N (S successes, P partials, F failures)

## Summary

{2-3 sentence overall take — what's working, what's friction, any systemic issues}

## Proposals

### 1. {skill-name} — {short title}

**Weight:** count × severity
**Evidence:** {N} runs on {dates}, issue: {one-line description}

**File:** `/absolute/path/to/file`

**OLD:**
```
{exact current text}
```

**NEW:**
```
{exact replacement text}
```

**Rationale:** {one paragraph — why this fixes the observed issue}

---

## Noted but not proposed

- {one-off issues with low severity, listed for awareness}

## Applying

To apply selected proposals, tell your orchestrator:
"apply the weekly-improve proposals from YYYY-MM-DD, numbers 1, 3" (or "all")
```

### 5. Notify the user

Send a summary notification via your preferred channel (email, Telegram, etc.) with:
- Subject: `Weekly Improve — YYYY-MM-DD — N proposals`
- Top 5 proposals in readable format (title, weight, rationale)
- Path to full proposals doc

If there are zero proposals: send a short "nothing to propose this week — N runs, all clean" note.

### 6. Create a review task

Create a task in your task manager:
- Name: `Review weekly-improve proposals from YYYY-MM-DD`
- Description: path to proposals file
- Due: today
- Priority: medium

### 7. Learnings

After completing, log this skill's own run:

```bash
~/tools/log-learning.sh weekly-improve \
  --result <success|partial|failed> \
  --issues '<concrete friction or None>' \
  --suggestions '<specific fixes or None>' \
  --notes '<N proposals written, K skills analyzed, M total runs>'
```

This creates a meta-loop — next week's run will see weekly-improve's own learnings too.
