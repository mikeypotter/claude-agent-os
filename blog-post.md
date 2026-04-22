# I Built an Operating System for My Claude Code Agents — Here's What's In It

I have one bot on Telegram that triages my email, processes my Todoist inbox, sends me a Buddhism teaching at 6am, scores my family's NHL playoff pool, reminds me to journal at night, and edits a long-range financial plan when I tell it about a new investment — all through a single Claude Code session that's been running for weeks.

It costs me about a dollar a day.

The trick isn't a clever prompt. It's that I stopped treating Claude Code as an interactive REPL and started treating it as a long-running daemon with structure around it. Specialist subagents. A skills library. Per-agent persistent memory. A cron pattern that pipes scheduled work into the live session instead of spawning fresh ones. And a small fleet of tools that watch the system improve itself.

I'm open-sourcing the patterns: **github.com/mikeypotter/claude-agent-os** (link goes live when the scaffold is done — placeholder for now).

This post is the tour.

## The architecture

One main agent — I call mine `andy` — sits at the front. It does no work itself. Its only job is to read the incoming message (Telegram, email, cron tick, whatever), decide which specialist should handle it, and dispatch.

Behind `andy` are about fourteen specialists. A few examples from my setup:

- `assistant` — calendar, email, Todoist, general life ops
- `health` — workouts, sleep, nutrition logging
- `finance` — Wealthsimple balances, the long-range plan, trust-tax stuff
- `parenting` — notes on the kids, school stuff, family logistics
- `coaching` — golf practice plans, Trackman data
- `saas-dev` — actual code work on my product
- `home` — house projects, cabin, hot tub chemistry

Each one is just a markdown file at `~/.claude/agents/<name>.md` with a system prompt, a list of allowed tools, a list of skills it can invoke, and a pointer to its own memory directory. That's it. The agent file is maybe 200 lines. The intelligence is in the routing and the boundaries.

The reason this works is the boundaries. `health` doesn't know how to send email. `finance` can't touch the parenting notes. When `andy` routes to a specialist, that specialist gets a clean context window with only the tools and memory relevant to its job. No bleed.

## The four pillars

### 1. Agents

Specialist subagents with sharp boundaries. The frontmatter tells the harness which tools to expose and which model to use:

```yaml
---
name: finance
description: Personal finance, investments, tax filing
model: claude-opus-4-7
tools: Bash, Read, Write, Edit, Grep, Glob
skills: financial-planner, wealthsimple-balances, trust-tax-file
---
```

The body of the agent file is the persona, the rules, and a pointer to its memory index. Nothing fancy. The discipline is in keeping the role tight — when an agent's responsibilities start sprawling, you split it.

### 2. Skills

Skills are reusable playbooks. Any agent can invoke any skill it's been granted. A `SKILL.md` is just a structured prompt: when to trigger, what inputs it expects, what outputs it produces, and step-by-step instructions.

Example frontmatter from one of mine:

```yaml
---
name: weekly-improve
description: Reads the last 7 days of skill learnings logs, identifies recurring failures, and drafts proposed edits to skills and agents.
trigger: Manual or Sunday cron
inputs: None
outputs: Diff suggestions written to /tmp/weekly-improve-<date>.md
---
```

The win here is that skills are versioned, testable, and shareable across agents. When I rewrite the `trust-tax-file` skill, every agent that uses it gets the upgrade for free. No copy-paste. No drift.

### 3. Memory

Each agent has its own memory directory at `~/.claude/agent-memory/<agent>/`. Inside is a `MEMORY.md` index file plus one markdown file per memory. The index is loaded into context at the start of every session for that agent — the individual files are read on demand.

There are four memory types: `user`, `feedback`, `project`, `reference`. The taxonomy matters less than the discipline of writing them. The rule I follow: if I correct an agent twice on the same thing, that's a feedback memory. If a project decision has a non-obvious "why" behind it, that's a project memory. If something is in the code or in git history, it does not go in memory.

The result is that my `finance` agent remembers I file taxes for a family trust, that the accountant wants AngelList distributions in a specific column format, and that I prefer to see net worth in CAD with a USD breakdown. It does not remember things it can re-derive by reading a file.

### 4. Cron → tmux

This is the pattern I'm proudest of. It's also the one that took me the longest to find.

The naive way to schedule Claude work is `claude --print "do the thing"` from a cron job. It works, but every invocation pays the full startup cost: load all agent definitions, run startup hooks, blow past your prompt cache, spend a few cents and several seconds before the model has even looked at your prompt.

The better way: keep one `claude` session running inside `tmux`, and have cron jobs `tmux send-keys` the prompt into the live session.

```bash
# Old: 5-10 seconds of startup, fresh cache, $0.04 per run
0 6 * * * claude --print "Send me today's Buddhism teaching"

# New: instant, warm cache, $0.005 per run
0 6 * * * tmux send-keys -t andy "Send me today's Buddhism teaching" Enter
```

The session stays warm. The prompt cache stays warm. Startup hooks run once, not 47 times a day. And because the orchestrator is a single long-lived context, it can hold weak state across runs ("I already pinged him about this an hour ago, don't again").

The session does need a watchdog — `tmux` panes die, cron jobs need a target — but that's twenty lines of bash. Worth it.

## The meta-tooling

The agents are the visible part. The boring part is what makes the system durable.

- **`log-learning.sh`** — every skill run ends with a structured log entry: result (success/partial/failed), issues, suggestions, notes. One line per run, written to `~/.claude/agent-memory/learnings/`. The cost is one bash call per skill. The payoff is below.

  ```bash
  ~/tools/log-learning.sh trust-tax-file \
    --result partial \
    --issues 'AngelList distributions column was wrong' \
    --suggestions 'Ask accountant for new template before next run' \
    --notes 'Generated 2025 trust tax worksheet, accountant rejected col format'
  ```

- **`weekly-improve` skill** — runs every Sunday. Reads the last seven days of learnings, clusters recurring failures, and proposes specific edits to skills or agent prompts. I review and apply (or don't). The system improves itself, but I'm still in the loop on what changes.

- **`skill-qa.py`** — a tiny test harness that loads each load-bearing skill and checks it parses, has the required frontmatter fields, and points at files that actually exist. Sunday smoke tests catch the silent rot of a renamed file or a deleted tool.

- **`cron-registry.md` + `cron-sync.sh`** — single source of truth for every scheduled job. The registry is markdown. `cron-sync.sh` reads it and rewrites the actual crontab. No more "what is this cron job and did I write it" archaeology.

- **`validate-markdownv2.py`** — a `PreToolUse` hook on the Telegram reply tool. Telegram's MarkdownV2 has aggressive escape rules and the model gets them wrong constantly. The hook catches the error before the API call fires and returns a clear correction. Saves me from "Bad Request: can't parse entities" nine times out of ten.

## The Gmail push listener

One specific piece worth calling out because it took me a few iterations to get right.

I used to poll Gmail every five minutes from a cron job. Latency was terrible (up to five minutes between an email arriving and the agent reacting), and the polling job was the noisiest line in my logs.

Replaced it with Gmail's Pub/Sub push: a Cloud Function receives the watch notification, posts to my server, and the agent reacts in under a second. The trick is dedupe — applying a label triggers a new watch notification, which would re-trigger the agent in a loop. So the listener filters out events where the only change is a label-add by a known automation. Sub-second latency, no polling, no loops.

## Why open-source it

The patterns are valuable. My personal data is not.

What's general: the orchestrator-and-specialists shape, the memory taxonomy, the cron→tmux pattern, the learnings loop, the validation hooks. These work for anyone running a non-trivial agent setup, regardless of whether they're scoring a hockey pool or running a startup's on-call rotation.

What's specific: the fact that my `parenting` agent knows my kids' names and my `finance` agent knows my net worth. None of that ships.

## What's in the repo

- 3 generic agent templates (`assistant`, `dev`, `home`) — strip-down versions of mine
- 3 example skills (`inbox-triage`, `weekly-improve`, `learnings-log-example`)
- 8-10 generic tools (`log-learning.sh`, `cron-sync.sh`, `validate-markdownv2.py`, `skill-qa.py`, the tmux watchdog, etc.)
- Architecture docs explaining each pillar
- A 30-minute quick-start that gets you from `git clone` to a working `andy` orchestrator on Telegram

## What's not in the repo

- My specific agents (no `parenting`, no `coaching`, no `finance`)
- Any personal data, memories, journals, or family info
- Any code from my SaaS products
- API keys, obviously

You'll need to bring your own Telegram bot token, your own Anthropic key, and your own taste for what specialists you actually need.

---

Repo: **github.com/mikeypotter/claude-agent-os** (placeholder while I scaffold)
License: MIT.
Fork it, build something, and tell me what you made. I want to see the weird shapes other people's setups take.
