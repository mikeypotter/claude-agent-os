#!/usr/bin/env python3
"""
PreToolUse hook: validates MarkdownV2 text before sending to Telegram.

Exits 2 with a descriptive error if unescaped reserved chars are found.
Claude Code's hook system will block the tool call and show the error
to the model, allowing it to fix the text before sending.

Install as a PreToolUse hook in your Claude Code settings.json:
  {
    "hooks": {
      "PreToolUse": [
        {
          "matcher": "mcp__.*telegram.*__reply",
          "hooks": [{"type": "command", "command": "python3 ~/tools/validate-markdownv2.py"}]
        }
      ]
    }
  }

Adjust the matcher to match your Telegram MCP tool name.
"""
import json
import re
import sys

# Telegram's full set of reserved MarkdownV2 characters
RESERVED = set(r'_*[]()~`>#+-=|{}.!')


def validate(text: str) -> list[tuple[int, str]]:
    """Return list of (offset, char) for unescaped reserved chars in plain text regions."""
    # Strategy: replace valid formatting constructs with same-length whitespace,
    # then scan the remainder for unescaped reserved chars.

    masked = list(text)

    def mask(start: int, end: int):
        for i in range(start, end):
            masked[i] = ' '

    pos = 0
    length = len(text)

    while pos < length:
        ch = text[pos]

        # Code block: ```...```
        if text[pos:pos+3] == '```':
            end = text.find('```', pos + 3)
            if end != -1:
                mask(pos, end + 3)
                pos = end + 3
                continue

        # Inline code: `...`
        if ch == '`':
            end = text.find('`', pos + 1)
            if end != -1:
                mask(pos, end + 1)
                pos = end + 1
                continue

        # Link: [text](url)
        if ch == '[':
            m = re.match(r'\[([^\]]*)\]\(([^)]*)\)', text[pos:])
            if m:
                mask(pos, pos + m.end())
                pos += m.end()
                continue

        # Bold: *...*  Italic: _..._
        if ch in ('*', '_'):
            end = text.find(ch, pos + 1)
            if end != -1:
                mask(pos, end + 1)
                pos = end + 1
                continue

        # Blockquote: > at line start
        if ch == '>' and (pos == 0 or text[pos - 1] == '\n'):
            mask(pos, pos + 1)
            pos += 1
            continue

        pos += 1

    # Scan masked text for unescaped reserved chars
    violations = []
    i = 0
    while i < length:
        ch = masked[i]
        if ch in RESERVED:
            # Check if it was escaped in the original text
            if i == 0 or text[i - 1] != '\\':
                violations.append((i, text[i]))
        i += 1

    return violations


def main():
    raw = sys.stdin.read()
    try:
        payload = json.loads(raw)
    except json.JSONDecodeError:
        sys.exit(0)  # Not our problem

    tool_name = payload.get("tool_name", "")

    # Only validate Telegram reply tools with markdownv2 format
    # Adjust this check if your Telegram MCP tool has a different name
    if "telegram" not in tool_name.lower() or "reply" not in tool_name.lower():
        sys.exit(0)

    tool_input = payload.get("tool_input", {})
    if tool_input.get("format") != "markdownv2":
        sys.exit(0)

    text = tool_input.get("text", "")
    if not text:
        sys.exit(0)

    violations = validate(text)
    if not violations:
        sys.exit(0)

    # Format error message pointing to the first few violations
    msgs = []
    for offset, char in violations[:5]:  # cap at 5 to avoid noise
        msgs.append(f"character '{char}' at byte offset {offset} must be escaped as \\{char}")

    summary = "; ".join(msgs)
    print(
        f"MarkdownV2 validation failed: {summary}. "
        f"Escape reserved chars with a backslash (e.g. \\{violations[0][1]}).",
        file=sys.stderr,
    )
    sys.exit(2)


if __name__ == "__main__":
    main()
