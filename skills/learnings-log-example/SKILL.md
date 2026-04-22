---
name: learnings-log-example
description: Minimal example skill showing the learnings-logging pattern. Copy this as a starting point for new skills.
disable-model-invocation: false
---

# Learnings Log Example

This is a minimal example skill that shows the learnings-logging pattern. It doesn't do anything useful on its own — copy it as a starting point for new skills.

The key convention: every skill run ends with a structured log entry via `~/tools/log-learning.sh`. This is what feeds the weekly-improve loop.

---

## Step 1: Do your actual work

Replace this with your skill's real steps.

```bash
# Example: fetch some data
curl -s https://api.example.com/data > /tmp/result.json

# Example: process it
python3 ~/tools/process.py /tmp/result.json
```

---

## Step 2: Handle success and failure paths

Structure your skill so that both success and failure paths produce a learnings entry.

On success:
```bash
~/tools/log-learning.sh learnings-log-example \
  --result success \
  --issues 'None' \
  --suggestions 'None' \
  --notes 'Fetched N items from API. Processed and stored to ~/data/output.json.'
```

On partial success (some things worked, some didn't):
```bash
~/tools/log-learning.sh learnings-log-example \
  --result partial \
  --issues 'API returned 429 on second page — only processed 25/50 items' \
  --suggestions 'Add exponential backoff before second page fetch in Step 1' \
  --notes 'Processed 25 of 50 items. Rate limited on page 2. Output is incomplete.'
```

On failure:
```bash
~/tools/log-learning.sh learnings-log-example \
  --result failed \
  --issues 'API returned 503 — no data fetched' \
  --suggestions 'Add retry logic with 3 attempts before failing' \
  --notes 'Skill failed before producing any output. API was unreachable.'
```

---

## Learnings logging rules

- **Log every run** — clean runs too. Weekly-improve needs the baseline to distinguish "always fails" from "usually works but failed today".
- **Issues:** concrete friction from this specific run (API errors, wrong paths, missing data). Not "the skill could be better" — what actually went wrong today.
- **Suggestions:** specific, actionable fixes. Name the file, the line, the exact change. Not "make it more robust".
- **Notes:** one paragraph. What the skill did. What it produced. Nothing more.
- **Use 'None'** for empty Issues and Suggestions — do not leave them blank.

---

## Adapting this template

1. Replace the `name` in the frontmatter with your skill's name (lowercase, hyphenated)
2. Replace Step 1 with your actual logic
3. Keep the learnings logging block at the end — just change the skill name
4. If your skill has sub-steps that can fail independently, add a learnings call in each failure handler

The `disable-model-invocation` flag controls whether this skill can invoke a model call. Set to `false` if your skill needs reasoning/generation. Set to `true` for pure tool-execution skills (like inbox-triage) where you want strict step-following without creative interpretation.
