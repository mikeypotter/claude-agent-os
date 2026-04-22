# Architecture

## The orchestrator pattern

One long-lived Claude Code session routes all traffic. Specialist sub-agents do the actual work.

```
User / Telegram / Cron
         │
         ▼
   Orchestrator (tmux session)
   ├── Routes quick questions inline
   ├── Dispatches specialist work via Agent tool
   └── Surfaces results back to user
         │
         ├── assistant  (email, calendar, tasks, research)
         ├── dev        (code, deploys, architecture)
         └── <your-agent>  (whatever you need)
               │
               └── Reads SKILL.md → executes steps → logs learnings
```

## Why one orchestrator instead of many sessions?

**Single Telegram poller.** Claude Code's Telegram channel integration polls `getUpdates`. Two sessions both polling steal each other's messages — the first one to poll wins, the other never sees the update. One orchestrator session means one poller.

**Context accumulation.** The orchestrator session has context from every interaction in the current session. It knows what's running, what finished, what it just told you. Fresh sessions don't.

**Cron reliability.** When cron injects a message into the live session via `tmux send-keys`, the Telegram connection stays alive. If cron spawned a fresh `claude --print` subprocess, any Telegram notifications from that job would go through a different session — and the polling conflict above breaks them.

## Dispatch model

The orchestrator uses Claude Code's built-in `Agent` tool to spawn specialist sub-agents. Each sub-agent:
1. Reads its own agent definition (`~/.claude/agents/<name>.md`)
2. Loads its memory (`~/.claude/agent-memory/<name>/MEMORY.md`)
3. Executes the requested task
4. Returns results to the orchestrator

Sub-agents run with `run_in_background: true` for most tasks — the orchestrator stays responsive while work happens.

## Session startup

On every new orchestrator session:
1. Load memory (`~/.claude/agent-memory/orchestrator/MEMORY.md`)
2. Run startup checks (log monitors, watchdog verification, etc.)
3. Wait for messages

The orchestrator never uses `--continue`. Each session starts fresh — persistent memory handles cross-session context. `--continue` accumulates stale tool states and dead MCP references.

## Watchdog

`~/tools/watchdog.sh` runs every 2 minutes via cron and checks the orchestrator tmux session:

- **idle** — healthy, nothing to do
- **processing** — healthy unless stuck for >15 minutes (sends Escape)
- **awaiting_input** — sends Enter to unblock permission dialogs
- **crashed** — restarts the session
- **missing** — creates a new session

The watchdog writes state to `/tmp/agent-watchdog/` and alerts you (Telegram, email, or log) when something goes wrong.

## Memory system

Each agent has its own memory directory at `~/.claude/agent-memory/<agent-name>/`. See [memory.md](memory.md) for the full memory system documentation.

## Skills

Skills are the unit of reusable work. Each skill is a `SKILL.md` playbook that an agent reads and follows step by step. See [skills.md](skills.md) for the skill convention.

## Cron → tmux

Scheduled tasks inject messages into the orchestrator session instead of spawning fresh processes. See [cron-tmux.md](cron-tmux.md) for the full pattern.
