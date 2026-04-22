# Memory System

Each agent accumulates persistent memory across sessions. Memory is stored in files under `~/.claude/agent-memory/<agent-name>/` and survives session restarts. The orchestrator loads each agent's memory when that agent starts.

## Memory types

There are four types of memory. Choosing the right type makes retrieval easier and keeps the index meaningful.

### `user`

Information about the user: role, goals, preferences, domain knowledge. Shapes how the agent communicates and what it prioritizes.

Example:
```
type: user
---
Deep Go expertise, new to React and this project's frontend. Frame frontend
explanations in terms of backend analogues.
```

### `feedback`

Guidance the agent has received: what to avoid, what to keep doing, why. The most important type — prevents repeating the same mistakes.

Structure: lead with the rule, then a **Why:** line (the reason), then a **How to apply:** line (when it kicks in).

Example:
```
type: feedback
---
Do not use pipe tables in Telegram messages — use code blocks instead.

Why: Telegram MarkdownV2 renders pipes literally, making tables unreadable.
How to apply: Whenever formatting a structured output for Telegram, convert
tables to indented code blocks or bulleted lists.
```

### `project`

Information about ongoing work: what's being built, why, by when, key decisions. Decays quickly — always convert relative dates to absolute ones.

Structure: lead with the fact, then **Why:** and **How to apply:** lines.

Example:
```
type: project
---
Auth middleware rewrite is driven by compliance requirements, not tech debt.

Why: Legal flagged session token storage as non-compliant with new regulations.
How to apply: Scope decisions should favor compliance over ergonomics — don't
propose shortcuts that bypass token handling.
```

### `reference`

Pointers to external systems and resources: where to find things, what credentials/IDs to use, what format an API expects.

Example:
```
type: reference
---
Grafana latency dashboard: grafana.internal/d/api-latency
This is the oncall board — check it when editing request-path code.
```

## File structure

Each memory file is a markdown file with YAML frontmatter:

```markdown
---
name: <short descriptive name>
description: <one-line description used for retrieval relevance>
type: <user|feedback|project|reference>
---

<memory content here>
```

## MEMORY.md index

Each agent's memory directory has a `MEMORY.md` index file. This file is automatically loaded into the agent's context at session start. It contains one-line pointers to each memory file:

```markdown
# Memory Index

## User
- [user_expertise.md](user_expertise.md) — deep Go expertise, new to React frontend

## Feedback
- [feedback_telegram_tables.md](feedback_telegram_tables.md) — use code blocks not pipe tables in Telegram

## Project
- [project_auth_rewrite.md](project_auth_rewrite.md) — auth rewrite is compliance-driven, not tech debt

## Reference
- [reference_grafana.md](reference_grafana.md) — Grafana latency dashboard URL for oncall
```

Keep MEMORY.md under ~200 lines. Lines after that may be truncated. Keep each entry under 150 characters.

## What NOT to save

- Code patterns, architecture, file paths — read the current code instead
- Git history — `git log` is authoritative
- Debugging solutions — the fix is in the code; the commit message has context
- Ephemeral task details — current task state belongs in a plan, not memory
- Anything already in CLAUDE.md

## Lifecycle

Memory is written by the agent when it learns something worth keeping. The agent uses the Write tool to create new memory files and updates MEMORY.md to add a pointer.

Before acting on a memory, the agent should verify it's still current:
- If a memory names a file path → check the file exists
- If a memory names a function or flag → grep for it
- If a memory summarizes repo state → prefer `git log` or reading the code

A memory that was true when it was written may no longer be true.

## Search: QMD (recommended)

Once memory grows past ~20 files, linear loading of MEMORY.md starts bloating context and agents miss relevant memories. **The recommended fix is to install [QMD](https://github.com/tobi/qmd) — a markdown-aware semantic search MCP server by Tobi Lütke.**

QMD treats your memory directory (and any other markdown collections you point it at) as searchable corpora. It supports:

- **Lexical search** (BM25) — fast keyword lookup
- **Vector search** — semantic, meaning-based retrieval
- **Hybrid + reranking** — combine both for best results

Once installed, agents call `mcp__qmd__query` to find relevant memories instead of relying solely on MEMORY.md scanning. The OS works fine without QMD for small setups, but if you're running this seriously, install it early — the upgrade path from "works" to "scales" is one MCP install.

See [setup.md](setup.md) for QMD install steps.
