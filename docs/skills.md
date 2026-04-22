# Skills

A skill is a reusable playbook for a recurring task. It is a markdown file (`SKILL.md`) that an agent reads and follows step by step.

## Why skills instead of prompts?

Prompts live in conversation history. Skills live on disk. This means:
- Skills accumulate precision over time (the weekly-improve loop edits them)
- Skills are versionable in git
- Skills can reference external files, templates, and data without copying them into the prompt
- Multiple agents can share the same skill

## Skill structure

```markdown
---
name: skill-name
description: One-line description of what this skill does.
disable-model-invocation: false
---

# Skill Name

Brief intro: what this skill does, when it runs, any preconditions.

## Step 1: <Action>

Instructions for the first step. Be specific — include exact commands, expected outputs, decision rules.

```bash
# Include exact commands where possible
your-cli-tool --flag value
```

## Step 2: <Action>

...

## Learnings

After every run, log via `~/tools/log-learning.sh`:

```bash
~/tools/log-learning.sh skill-name \
  --result <success|partial|failed> \
  --issues '<concrete friction or None>' \
  --suggestions '<specific fixes or None>' \
  --notes '<one paragraph: what ran, what was produced>'
```
```

## Frontmatter fields

| Field | Required | Description |
|-------|----------|-------------|
| `name` | Yes | Skill identifier — used in `log-learning.sh` calls. Lowercase, hyphenated. |
| `description` | Recommended | Used in QMD indexing and agent skill lists. |
| `disable-model-invocation` | No | `true` means the agent should follow steps strictly without creative interpretation. Use for deterministic skills (triage, sync, etc.). `false` means reasoning is expected. Default: `false`. |

## Writing good skills

**Be specific, not abstract.** "List inbox emails" is vague. "Run `gws gmail users messages list --params '{\"userId\":\"me\",\"labelIds\":\"INBOX\",\"maxResults\":25}'` and for each result..." is actionable.

**Include decision rules.** Agents are better at following explicit rules than inferring intent. "Apply Needs Action when a real person asks a direct question. Apply Reference when it's informational. Default to Reference when uncertain." Better than: "use judgment."

**Document gotchas.** If your email CLI deduplicates by `threadId` but labels are per-message, say that explicitly. Write down what you learned the hard way.

**Keep steps numbered.** Easy to reference in learnings: "Step 2 failed because...".

## Learnings discipline

Every skill run — success or failure — should end with a `log-learning.sh` call. This is the input to the weekly-improve loop.

**Log every run.** Weekly-improve needs clean-run baselines to distinguish "this skill always fails" from "this skill usually works but failed today."

**Issues = concrete friction from this run.** Not "the skill could be better." What actually went wrong today: "API returned 429 on second page — rate limit not handled," "Missing file at ~/data/config.json," etc.

**Suggestions = specific, actionable fixes.** Name the file, the line, the exact change. "In inbox-triage/SKILL.md Step 3, add `sleep 1` between API calls to avoid rate limits" is a suggestion. "Make it more robust" is not.

**Notes = one paragraph.** What the skill did. What it produced. How many items. Nothing more.

## Where skills live

```
~/.claude/skills/
  inbox-triage/
    SKILL.md
    references/          # optional: reference files the skill reads
  weekly-improve/
    SKILL.md
  my-new-skill/
    SKILL.md
```

Skills referenced from agent files use the directory name as the skill name.

## Weekly-improve loop

The `weekly-improve` skill reads `~/data/agent-learnings/*.md` (one file per skill, written by `log-learning.sh`) and:

1. Clusters recurring issues across the week's runs
2. Drafts specific proposed edits to skill/agent files (exact OLD/NEW text)
3. Writes proposals to `~/data/agent-improvements/YYYY-MM-DD-proposals.md`
4. Emails/notifies you with a summary
5. Creates a review task

You review and apply the proposals you agree with. The agent never edits skill files on its own.

This creates a feedback loop: skills improve based on actual run data, not vague intuition.
