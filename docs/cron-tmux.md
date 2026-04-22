# Cron → tmux Pattern

## The problem with `claude --print` in cron

The obvious way to run a scheduled Claude task is:

```bash
# AVOID THIS
0 20 * * * claude --print "Run inbox triage" >> ~/logs/triage.log 2>&1
```

This works for simple cases but breaks down in practice:

1. **Telegram conflict.** Claude Code's Telegram channel integration uses long-polling (`getUpdates`). If your orchestrator session is already running, a cron-spawned `claude` process will start its own poll. Two pollers steal each other's messages — whichever polls first gets the update, the other never sees it. Your Telegram notifications become unreliable.

2. **Cold start overhead.** Every `claude --print` subprocess loads the full tool stack from scratch. For frequent cron jobs, this adds up.

3. **No shared context.** The cron subprocess doesn't know what the orchestrator has been doing. It can't check "is the user mid-conversation?" or "did the previous cron job fail?"

4. **Learnings logging is harder.** A `--print` subprocess exits when done. You can't easily chain it into the same Telegram reply thread.

## The solution: inject into the live session

Instead of spawning a new Claude process, deliver the cron message to the running orchestrator session via `tmux send-keys`:

```bash
0 20 * * * $HOME/tools/send-to-orchestrator.sh "[CRON] Run inbox-triage skill..."
```

`send-to-orchestrator.sh` does:
1. Checks the tmux session exists
2. Logs the send to `~/logs/send-to-orchestrator.log`
3. Appends a learnings-logging instruction to `[CRON]` messages
4. Injects the message into the session with `tmux send-keys -l` (literal mode)
5. Presses Enter to submit

The orchestrator receives it as a user message, sees the `[CRON]` prefix, and dispatches it to a background sub-agent via the `Agent` tool with `run_in_background: true`.

## Setup

### 1. Create the orchestrator tmux session

```bash
# Start the orchestrator
tmux new-session -d -s orchestrator
tmux send-keys -t orchestrator "cd ~ && claude --model claude-opus-4-5 --dangerously-skip-permissions --channels plugin:telegram@<your-marketplace>" Enter
```

Or use the included `run-orchestrator.sh` script (adapt paths and session name).

### 2. Set the session name

The default session name is `orchestrator`. To use a different name:

```bash
# Set via env var in crontab
ORCHESTRATOR_SESSION=myname
```

Or edit the default in `send-to-orchestrator.sh`.

### 3. Add cron jobs via the registry

Edit `~/cron-registry.md` and add entries to the `## Entries` table:

```markdown
| `0 20 * * *` | `$HOME/tools/send-to-orchestrator.sh "[CRON] Run inbox-triage skill..."` | Nightly inbox triage | (orchestrator session log) | inbox-triage |
```

Then apply:

```bash
python3 ~/tools/cron-sync.sh --apply
```

### 4. Verify

Check `~/logs/send-to-orchestrator.log` to confirm messages are being delivered. Check the orchestrator tmux pane to see them being received.

## The `[CRON]` prefix

Messages prefixed with `[CRON]` tell the orchestrator this is a scheduled task, not a user conversation:

1. Dispatch to background sub-agent (`run_in_background: true`)
2. Pick the right specialist agent based on the task
3. Reply with a single brief line — don't narrate the task
4. Notify the user only if the task says to (e.g. "telegram the result when done")

`send-to-orchestrator.sh` automatically appends a learnings-logging instruction to every `[CRON]` message, so dispatched agents know to call `log-learning.sh` when done.

## Gmail push as an alternative to polling cron

For email triage specifically, cron polling (every 5 minutes) adds latency. An alternative: Gmail push notifications via Pub/Sub and a systemd listener.

How it works:
1. Gmail's push API sends a notification to a Pub/Sub topic within seconds of a new email
2. A systemd service listens on the Pub/Sub subscription
3. On notification, it calls `send-to-orchestrator.sh` with the triage message

This gives sub-second latency instead of 5-minute polling. The setup is more complex (requires GCP project, OAuth, Pub/Sub topic, systemd service), but once running it's more reliable than polling.

This repo doesn't include the Gmail push listener (too much GCP-specific setup), but the pattern is documented here for reference. The key files you'd need:
- A Python listener that calls `subprocess.run(["python3", "gmail-push-listener.py"])` or similar
- A systemd unit that keeps the listener alive
- A `gmail-watch-renew.sh` that calls Gmail's `watch` API every 6 days (push subscriptions expire after 7 days)

## Watchdog

The orchestrator session can crash or get stuck. The watchdog (`~/tools/watchdog.sh`) runs every 2 minutes via cron and recovers:

- Detects session state from tmux pane content (idle/processing/awaiting_input/crashed)
- Sends Escape if stuck processing for >15 minutes
- Sends Enter if stuck on a permission dialog
- Restarts the session if crashed

Add the watchdog to crontab:

```
*/2 * * * * $HOME/tools/watchdog.sh >> $HOME/logs/watchdog.log 2>&1
```

This is the most important cron job in the system. Without it, a crashed session means all your scheduled tasks silently fail.
