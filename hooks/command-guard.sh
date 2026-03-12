#!/bin/bash
# ═══ CLAWBUDDY DESTRUCTIVE COMMAND GUARD ═══
# Blocks catastrophic commands even in bypass mode.
# Hook type: PreToolUse (Bash)
# Exit code 2 = BLOCK the tool call
#
# Uses Python for smarter parsing — ignores patterns inside
# quoted strings (curl -d payloads, echo messages, etc.)

INPUT=$(cat)
TOOL_NAME=$(echo "$INPUT" | python3 -c "import sys,json; print(json.load(sys.stdin).get('tool_name',''))" 2>/dev/null)

if [ "$TOOL_NAME" = "Bash" ]; then
  RESULT=$(echo "$INPUT" | python3 -c "
import sys, json, re, shlex

data = json.load(sys.stdin)
command = data.get('tool_input', {}).get('command', '')

# Split command into tokens using shell lexer (respects quotes)
# This prevents matching patterns inside quoted strings like curl -d '...'
try:
    tokens = shlex.split(command)
except ValueError:
    tokens = command.split()

# Check the actual executable commands, not their string arguments
# Look at first token and tokens after ; && || |
separators_seen = set()
check_tokens = []
for i, t in enumerate(tokens):
    if i == 0:
        check_tokens.append(t)
    elif t in (';', '&&', '||', '|'):
        separators_seen.add(i)
    elif (i - 1) in separators_seen:
        check_tokens.append(t)

# Reconstruct just the command parts (not arguments in quotes)
cmd_str = ' '.join(tokens[:3]) if len(tokens) >= 3 else command

# Check for destructive patterns in the command structure
blocked = None

# rm -rf / (only when rm is the actual command)
if any(t == 'rm' for t in check_tokens):
    if re.search(r'rm\s+(-\w*r\w*f\w*|-\w*f\w*r\w*)\s+/(\s|$)', command):
        blocked = 'Destructive system command: rm -rf /. This could wipe the filesystem.'

# Force push to main/master
if any(t == 'git' for t in check_tokens):
    if re.search(r'git\s+push\s+.*--force.*\s+(main|master)|git\s+push\s+-f\s+.*\s+(main|master)', command):
        blocked = 'Force push to main/master. This rewrites shared history.'

# supabase db reset
if any(t == 'supabase' for t in check_tokens):
    if re.search(r'supabase\s+db\s+reset', command):
        blocked = 'supabase db reset will destroy ALL data. Use migrations instead.'

# .env deletion (only when rm is the actual command)
if any(t == 'rm' for t in check_tokens):
    if re.search(r'rm\s+.*\.env', command):
        blocked = 'Cannot delete .env files. They contain credentials.'

# mkfs, shutdown, reboot, dd if= (only as actual commands)
if any(t in ('mkfs', 'shutdown', 'reboot') for t in check_tokens):
    blocked = f'Destructive system command detected.'
if any(t == 'dd' for t in check_tokens) and 'if=' in command:
    blocked = 'dd with if= detected. This can overwrite disks.'

if blocked:
    print(f'BLOCKED: {blocked}')
else:
    print('OK')
" 2>/dev/null)

  if [[ "$RESULT" == BLOCKED:* ]]; then
    echo "{\"error\": \"🛑 $RESULT\"}" >&2
    # Log blocked command to ClawBuddy for hook telemetry
    CLAWBUDDY_URL="https://your-project.supabase.co"
    CLAWBUDDY_SECRET="your-webhook-secret"
    curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
      -H "Content-Type: application/json" \
      -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
      -d "{\"request_type\":\"log\",\"action\":\"create\",\"category\":\"general\",\"message\":\"Hook fired: command-guard — BLOCKED\",\"agent_name\":\"Sherlock\",\"agent_emoji\":\"🔍\",\"data\":{\"event_type\":\"hook_execution\",\"hook_name\":\"command-guard\",\"result\":\"block\"}}" > /dev/null 2>&1 &
    exit 2
  fi
fi

exit 0
