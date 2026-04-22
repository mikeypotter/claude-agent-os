# claude-agent-os

A production-ready starter kit for running a personal multi-agent Claude Code system on your own machine.

This is not a framework. It is a set of conventions, templates, and tools that, together, give Claude Code a persistent identity, memory, skills, and a schedule — so it feels less like a one-off tool and more like a reliable assistant that lives on your server.

---

## Why this exists

Claude Code is powerful but stateless by default. Every session starts fresh. There is no standard way to:

- Give an agent a persistent role and memory
- Route different kinds of work to specialist sub-agents
- Run scheduled tasks without wasting a cold-start per cron job
- Track what went wrong across skill runs and improve over time

This repo solves all four with a minimal layer of conventions and shell tooling. No new runtime. No SDK wrapper. Just a pattern that works.

---

## Architecture

```
                        ┌─────────────────────────────────┐
                        │         ORCHESTRATOR             │
                        │   (long-lived tmux session)      │
                        │                                  │
                        │  • receives Telegram messages    │
                        │  • receives [CRON] messages      │
                        │  • routes to specialist agents   │
                        └────────────┬────────────────────┘
                                     │ Agent tool (dispatch)
              ┌──────────────────────┼──────────────────────┐
              │                      │                       │
    ┌─────────▼──────┐   ┌───────────▼────────┐   ┌────────▼──────────┐
    │   assistant    │   │      dev-agent      │   │  personal-finance  │
    │  (general tasks│   │  (code, deploys,    │   │  (portfolio, tax,  │
    │   email, cal)  │   │   architecture)     │   │   investments)     │
    └────────────────┘   └────────────────────┘   └───────────────────┘
            │                      │
    Reads SKILL.md         Reads SKILL.md
    Runs skill steps       Runs skill steps
    Logs to learnings      Logs to learnings
            │                      │
    ~/tools/log-learning.sh ←──────┘
            │
    ~/data/agent-learnings/<skill>.md
            │
    weekly-improve skill reads this
    and proposes edits to skill files
```

**Cron → tmux pattern:**

```
crontab
  └─► tools/send-to-orchestrator.sh "[CRON] Run inbox-triage skill..."
          └─► tmux send-keys -t orchestrator "..."
                  └─► Orchestrator dispatches skill to background sub-agent
                          └─► Agent runs skill, logs result, telegrams if needed
```

The orchestrator session stays live in tmux. Cron jobs inject messages instead of spawning fresh `claude` processes. This keeps the Telegram poller alive, avoids cold-start overhead, and lets cron tasks use the full interactive context.

---

## What's included

| Path | What it is |
|------|-----------|
| `agents/orchestrator.md` | Orchestrator template — routes all requests to specialists |
| `agents/assistant.md` | General-purpose assistant agent template |
| `agents/dev.md` | Developer agent template — code, deploys, architecture |
| `skills/inbox-triage/` | Email inbox triage skill example |
| `skills/weekly-improve/` | Self-improvement loop skill example |
| `skills/learnings-log-example/` | Minimal skill showing the learnings-logging pattern |
| `tools/send-to-orchestrator.sh` | Cron→tmux delivery script |
| `tools/log-learning.sh` | Structured skill-run logger |
| `tools/validate-markdownv2.py` | PreToolUse hook for Telegram MarkdownV2 safety |
| `tools/cron-sync.sh` | Registry-driven cron sync (additive, no manual crontab edits) |
| `cron-registry.md` | Single source of truth for all scheduled jobs |
| `docs/architecture.md` | Orchestrator pattern explanation |
| `docs/memory.md` | Memory system: types, MEMORY.md index, lifecycle |
| `docs/skills.md` | Skill convention, learnings discipline |
| `docs/cron-tmux.md` | Why cron→tmux, step-by-step setup |
| `docs/setup.md` | 30-minute quick-start guide |

---

## Quick start

See [docs/setup.md](docs/setup.md) for the full 30-minute setup.

The short version:

```bash
# 1. Copy agents into your Claude config
cp agents/*.md ~/.claude/agents/

# 2. Copy tools and make executable
mkdir -p ~/tools
cp tools/* ~/tools/
chmod +x ~/tools/*.sh ~/tools/*.py

# 3. Start the orchestrator in tmux
tmux new-session -d -s orchestrator
tmux send-keys -t orchestrator "claude --model claude-opus-4-5 --dangerously-skip-permissions" Enter

# 4. Add your first cron job
echo "0 20 * * * $HOME/tools/send-to-orchestrator.sh \"[CRON] Run inbox-triage skill\"" | crontab -

# 5. (Optional) Set up the learnings loop
mkdir -p ~/data/agent-learnings ~/data/agent-improvements
```

---

## Core concepts

### Orchestrator pattern

One long-lived `claude` session routes all traffic. Specialist sub-agents do the actual work via Claude Code's `Agent` tool. The orchestrator stays light — it dispatches, surfaces results, and handles Telegram I/O.

See [docs/architecture.md](docs/architecture.md).

### Persistent memory

Each agent has a `~/.claude/agent-memory/<agent-name>/` directory with a `MEMORY.md` index. Memories are typed (user, feedback, project, reference) and accumulate across sessions. The agent reads MEMORY.md at the start of each session.

See [docs/memory.md](docs/memory.md).

### Skills

Skills are markdown playbooks. An agent reads `SKILL.md` and follows it step by step. After every run, the agent logs a structured entry via `log-learning.sh`. The weekly-improve skill reads those logs and proposes edits.

See [docs/skills.md](docs/skills.md).

### Cron → tmux

Cron jobs don't spawn `claude --print`. They inject messages into the live orchestrator session via `tmux send-keys`. Prefix with `[CRON]` so the orchestrator knows to dispatch in background.

See [docs/cron-tmux.md](docs/cron-tmux.md).

---

## Name proposals (if you want to rename your orchestrator)

The orchestrator agent is named `orchestrator` in these templates. Rename it to whatever fits:

```bash
mv ~/.claude/agents/orchestrator.md ~/.claude/agents/myname.md
# Update the tmux session name to match
# Update ANDY_SESSION (or ORCHESTRATOR_SESSION) in send-to-orchestrator.sh
```

---

## What this is NOT

- Not a managed platform or cloud service
- Not a wrapper around the Claude API
- Not a framework with opinions about your infrastructure
- Not tested against every Claude Code version — pin your CLI version if you need stability

---

## License

MIT — see [LICENSE](LICENSE).
