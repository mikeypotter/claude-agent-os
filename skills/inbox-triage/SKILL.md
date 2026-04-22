---
name: inbox-triage
description: Automatically classifies new emails into GTD labels. Runs silently via cron. No user interaction required.
disable-model-invocation: true
---

# Inbox Triage

Automatically classifies new emails into your GTD labels. Designed to run silently every N minutes via cron — no interaction required.

---

## Configuration

Before using this skill, fill in:

1. **Your email addresses** — any address that counts as "from you" (list all aliases)
2. **Your label IDs** — Gmail label IDs for each GTD bucket
3. **Your email CLI** — this example uses `gws` but adapt to your setup

```
Your addresses:
- <your-email@domain.com>
- <your-alias@domain.com>

Label IDs (get from Gmail API or your email CLI):
- Needs Action:  <LABEL_ID_NEEDS_ACTION>
- Waiting Reply: <LABEL_ID_WAITING_REPLY>
- Reference:     <LABEL_ID_REFERENCE>
- Low Priority:  <LABEL_ID_LOW_PRIORITY>
```

---

## Step 1: Fetch Unlabeled Inbox Messages

List messages that are in INBOX but have no GTD label yet.

```bash
# Example using gws CLI (replace with your email tool)
gws gmail users messages list \
  --params '{"userId":"me","labelIds":"INBOX","maxResults":25}'
```

For each message, fetch its metadata and classify it.

---

## Step 2: Classify Each Message

Apply exactly one label per message. Be decisive — every email gets a label.

### Classification Rules

**Apply `Low Priority` when:**
- Marketing, promotional, or loyalty/rewards emails
- Automated notifications with no required action (service status, digests)
- Newsletters and subscription emails
- Social media notifications

**Apply `Reference` when:**
- Booking or reservation confirmations
- Financial document availability notices
- Reference info shared by others (FYI emails)
- Government or informational notices requiring no action
- Any automated email that's useful to remember but needs no response

**Apply `Needs Action` when:**
- A real person sent a direct message asking something or requesting a decision
- A vendor or service provider replied with questions or scheduling info
- Legal or professional correspondence requires review or action
- Any email with a clear question, request, or deadline directed at you

**Default rules:**
- When unsure between Reference and Needs Action → use `Reference`
- When unsure between Low Priority and anything else → use `Low Priority`

---

## Step 3: Apply Label and Archive

Apply the label and remove from inbox in a single operation.

```bash
# Example using gws CLI
gws gmail users messages modify \
  --params '{"userId":"me","id":"<MSG_ID>"}' \
  --json '{"addLabelIds":["<LABEL_ID>"],"removeLabelIds":["INBOX"]}'
```

Run all label operations in parallel for speed.

---

## Step 4: Handle Waiting-Reply Threads

Check for threads you labeled "Waiting Reply" where someone has replied.

**Important:** Gmail labels are per-message, not per-thread. Always deduplicate by `threadId` and evaluate only the latest message per thread.

For each thread labeled Waiting Reply:
1. Get all messages in the thread
2. Find the latest message (highest `internalDate`)
3. If the latest message is NOT from you → a reply arrived, reclassify
4. If the latest message IS from you → still waiting, leave it alone

When reclassifying an arrived reply:
- Remove "Waiting Reply" from ALL messages in the thread
- Apply new label to the latest message:
  - Reply requires action → `Needs Action`
  - Confirmation or FYI → `Reference`
  - Default: `Needs Action`

---

## Step 5: Log

Append a one-line summary to `~/logs/inbox-triage.log`:

```
[TIMESTAMP] Labeled N new emails (X needs-action, X reference, X low-priority). Reclassified Y waiting-reply threads.
```

If nothing to do: `[TIMESTAMP] Nothing to label.`

---

## Rules

- Never remove an existing GTD label — only add
- Never modify SENT, DRAFTS, SPAM, or TRASH
- Run label operations in parallel
- This runs silently — do not send notifications unless the skill itself fails
- Be decisive. Every email gets one label. No skipping.

---

## Learnings

After every run, log via `~/tools/log-learning.sh`:

```bash
~/tools/log-learning.sh inbox-triage \
  --result <success|partial|failed> \
  --issues '<concrete friction or None>' \
  --suggestions '<specific fixes or None>' \
  --notes '<one paragraph: what ran, how many emails, any issues>'
```
