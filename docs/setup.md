# Setup Guide

This guide gets you from zero to a running orchestrator with memory, skills, and a scheduled task in about 30 minutes.

## Prerequisites

- Claude Code CLI installed (`claude --version`)
- tmux installed (`tmux -V`)
- A Unix-like system (Linux, macOS)
- Optional: A Telegram bot (for notifications) — skip for now if you don't have one

## Step 1: Copy agent templates (5 min)

Copy the agent templates into your Claude config directory:

```bash
# Create the agents directory if it doesn't exist
mkdir -p ~/.claude/agents

# Copy the templates
cp claude-agent-os/agents/orchestrator.md ~/.claude/agents/
cp claude-agent-os/agents/assistant.md ~/.claude/agents/
cp claude-agent-os/agents/dev.md ~/.claude/agents/
```

Then personalize each template:

**orchestrator.md:**
- Update the agents table to match what you want (remove dev if not needed, add others)
- The tmux session name defaults to `orchestrator` — leave it or change it to your name

**assistant.md:**
- Fill in `## About the User` with your name, email, location, role
- Update `## Email Management` to match your email workflow
- Update `## Tasks` to point to your task manager

**dev.md:**
- Fill in `## Stack` with your actual tech stack
- Add your deployment commands to `## Key Commands`
- Add your project-specific gotchas to `## Important Quirks`

## Step 2: Set up memory directories (2 min)

```bash
mkdir -p ~/.claude/agent-memory/orchestrator
mkdir -p ~/.claude/agent-memory/assistant
mkdir -p ~/.claude/agent-memory/dev

# Create empty MEMORY.md index files
for agent in orchestrator assistant dev; do
  cat > ~/.claude/agent-memory/$agent/MEMORY.md << 'EOF'
# Memory Index

<!-- Add memory pointers here as your agents accumulate knowledge -->
<!-- Format: - [filename.md](filename.md) — one-line description -->
EOF
done
```

## Step 3: Install tools (3 min)

```bash
mkdir -p ~/tools

cp claude-agent-os/tools/send-to-orchestrator.sh ~/tools/
cp claude-agent-os/tools/log-learning.sh ~/tools/
cp claude-agent-os/tools/validate-markdownv2.py ~/tools/
cp claude-agent-os/tools/cron-sync.sh ~/tools/

chmod +x ~/tools/send-to-orchestrator.sh ~/tools/log-learning.sh ~/tools/validate-markdownv2.py ~/tools/cron-sync.sh
```

## Step 4: Copy skills (2 min)

```bash
mkdir -p ~/.claude/skills

cp -r claude-agent-os/skills/inbox-triage ~/.claude/skills/
cp -r claude-agent-os/skills/weekly-improve ~/.claude/skills/
cp -r claude-agent-os/skills/learnings-log-example ~/.claude/skills/
```

Personalize `inbox-triage/SKILL.md`:
- Add your email addresses (the addresses that count as "from you")
- Add your label IDs (get these from your email CLI or Gmail API)
- Update the email CLI commands to match your setup

## Step 5: Set up the learnings data directories (1 min)

```bash
mkdir -p ~/data/agent-learnings
mkdir -p ~/data/agent-improvements
mkdir -p ~/logs/cron
```

## Step 6: Start the orchestrator (5 min)

Start a tmux session and launch Claude Code:

```bash
tmux new-session -d -s orchestrator

# Without Telegram (simpler to start)
tmux send-keys -t orchestrator "cd ~ && claude --model opus --dangerously-skip-permissions" Enter

# With Telegram (requires Telegram bot setup — see below)
# tmux send-keys -t orchestrator "cd ~ && claude --model opus --dangerously-skip-permissions --channels plugin:telegram@<marketplace-url>" Enter
```

Attach to the session to see it:

```bash
tmux attach -t orchestrator
```

You should see Claude Code starting up. Detach with `Ctrl+B D`.

## Step 7: Set up cron (5 min)

Copy the registry template:

```bash
cp claude-agent-os/cron-registry.md ~/cron-registry.md
```

Edit `~/cron-registry.md` to customize the scheduled jobs. The template includes:
- A watchdog job (runs every 2 minutes — keep this)
- A nightly inbox-triage example
- A weekly-improve example

Apply the crontab:

```bash
python3 ~/tools/cron-sync.sh --apply
```

Verify:

```bash
crontab -l
```

## Step 8: Verify everything works (5 min)

Test the message injection:

```bash
~/tools/send-to-orchestrator.sh "Hello, what's today's date?"
```

Attach to the session and watch the message appear:

```bash
tmux attach -t orchestrator
```

The orchestrator should respond. Detach with `Ctrl+B D`.

Test the learnings logger:

```bash
~/tools/log-learning.sh test-skill \
  --result success \
  --issues 'None' \
  --suggestions 'None' \
  --notes 'Test entry to verify log-learning.sh is working correctly.'

cat ~/data/agent-learnings/test-skill.md
```

## Recommended: Install QMD for memory search

Once memory grows past ~20 files, linear MEMORY.md loading bloats agent context and degrades retrieval. The recommended fix is [QMD](https://github.com/tobi/qmd) — a markdown-aware semantic search MCP server by Tobi Lütke.

Install QMD as an MCP server, then point it at your memory directories. Agents can call `mcp__qmd__query` to find relevant memories with hybrid lexical + semantic search instead of relying on linear MEMORY.md scanning.

You can run Agent OS without QMD for small setups, but if you're running this seriously, install it early — see [docs/memory.md](memory.md#search-qmd-recommended) for the rationale and the QMD repo for install steps.

## Optional: Telegram setup

To receive notifications and send messages via Telegram:

1. Create a Telegram bot via @BotFather and get the bot token
2. Install the Telegram channel plugin for Claude Code
3. Configure the `--channels` flag in your orchestrator startup command

The Telegram plugin handles all the polling and message delivery. Your orchestrator agent needs a Telegram MCP tool (e.g., `mcp__plugin_telegram_telegram__reply`) to send messages.

## Optional: watchdog alerts

The watchdog script logs to `~/logs/watchdog.log` by default. To also send Telegram alerts when the session crashes:

Edit `~/tools/watchdog.sh`, find the `alert()` function, and uncomment (or add) your notification method.

## What's next?

- **Add a skill:** copy `skills/learnings-log-example/SKILL.md` as a starting point, fill in your steps, add it to your agent's skills list
- **Add an agent:** copy `agents/assistant.md` as a starting point, give it a specialty, add it to `orchestrator.md`'s agents table
- **Add a cron job:** add a row to `~/cron-registry.md`, run `cron-sync.sh --apply`
- **Check your first week's learnings:** after a week, the weekly-improve skill will surface what's working and what isn't

## Troubleshooting

**Orchestrator session not found:**
```bash
tmux ls  # list all sessions
# If orchestrator is not there, start it again
```

**Cron messages not arriving:**
```bash
cat ~/logs/send-to-orchestrator.log  # check if messages are being sent
tmux attach -t orchestrator          # watch the session directly
```

**Learnings not being written:**
```bash
# Check if the skill agent is calling log-learning.sh
cat ~/data/agent-learnings/<skill-name>.md
# If it's empty or missing, the skill's SKILL.md needs a learnings logging section
```

**Memory not persisting:**
```bash
# Check that MEMORY.md index exists and points to the right files
cat ~/.claude/agent-memory/<agent-name>/MEMORY.md
ls ~/.claude/agent-memory/<agent-name>/
```
