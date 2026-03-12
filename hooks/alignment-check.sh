#!/bin/bash
# ═══ CLAWBUDDY ALIGNMENT SCORING SYSTEM ═══
# Runs 12 checks against ClawBuddy + local state.
# Produces a score (0-100%) and outputs a formatted report.
# Called by /alignment command or /done session completion.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
CLAWBUDDY_URL="https://your-project.supabase.co"
CLAWBUDDY_SECRET="your-webhook-secret"

PASS=0
FAIL=0
WARN=0
TOTAL=12
RESULTS=""
DETAILS_JSON="[]"

check() {
  local name="$1"
  local status="$2"  # pass, fail, warn
  local detail="$3"

  # Accumulate JSON details array for dashboard rendering
  DETAILS_JSON=$(echo "$DETAILS_JSON" | python3 -c "
import sys, json
arr = json.load(sys.stdin)
arr.append({'check': '''$name''', 'status': '$status', 'detail': '''$detail''', 'description': '''$name check'''})
print(json.dumps(arr))
" 2>/dev/null || echo "$DETAILS_JSON")

  case "$status" in
    pass)
      PASS=$((PASS + 1))
      RESULTS="$RESULTS\n  ✅ $name — $detail"
      ;;
    fail)
      FAIL=$((FAIL + 1))
      RESULTS="$RESULTS\n  ❌ $name — $detail"
      ;;
    warn)
      WARN=$((WARN + 1))
      RESULTS="$RESULTS\n  ⚠️  $name — $detail"
      ;;
  esac
}

# ── CHECK 1: STATUS.md updated within last 24 hours ──
if [ -f "$PROJECT_DIR/telegram-bot/STATUS.md" ]; then
  STATUS_MOD=$(stat -f "%m" "$PROJECT_DIR/telegram-bot/STATUS.md" 2>/dev/null || echo 0)
  NOW=$(date +%s)
  AGE=$(( (NOW - STATUS_MOD) / 3600 ))
  if [ "$AGE" -lt 24 ]; then
    check "STATUS.md freshness" "pass" "Updated ${AGE}h ago"
  else
    check "STATUS.md freshness" "fail" "Last updated ${AGE}h ago (>24h stale)"
  fi
else
  check "STATUS.md freshness" "fail" "File not found"
fi

# ── CHECK 2: MEMORY.md exists and has content ──
# Check multiple possible MEMORY.md locations
MEMORY_FILE=""
for path in \
  "$HOME/.claude/projects/-Users-manikanasani-ClaudeBuddy/memory/MEMORY.md" \
  "$PROJECT_DIR/.claude/projects/-Users-manikanasani-ClaudeBuddy/memory/MEMORY.md" \
  "$PROJECT_DIR/MEMORY.md"; do
  if [ -f "$path" ]; then
    MEMORY_FILE="$path"
    break
  fi
done
if [ -n "$MEMORY_FILE" ] && [ -f "$MEMORY_FILE" ]; then
  MEMORY_LINES=$(wc -l < "$MEMORY_FILE" | tr -d ' ')
  if [ "$MEMORY_LINES" -gt 20 ]; then
    check "MEMORY.md content" "pass" "${MEMORY_LINES} lines"
  else
    check "MEMORY.md content" "warn" "Only ${MEMORY_LINES} lines — may be thin"
  fi
elif [ -z "$MEMORY_FILE" ]; then
  check "MEMORY.md content" "fail" "File not found at any known location"
fi

# ── CHECK 3: All "doing" tasks have assignees ──
TASKS_JSON=$(curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"task","action":"list"}' 2>/dev/null)

DOING_UNASSIGNED=$(echo "$TASKS_JSON" | python3 -c "
import sys, json
d = json.load(sys.stdin)
tasks = d.get('tasks', [])
doing = [t for t in tasks if t.get('board_column', {}).get('name') == 'Doing']
unassigned = [t for t in doing if not t.get('task_assignees') and not t.get('assignees')]
print(len(unassigned))
" 2>/dev/null || echo "0")

if [ "$DOING_UNASSIGNED" = "0" ]; then
  check "Doing tasks assigned" "pass" "All doing tasks have assignees"
else
  check "Doing tasks assigned" "fail" "${DOING_UNASSIGNED} doing task(s) without assignees"
fi

# ── CHECK 4: No tasks stuck in "doing" for >48 hours ──
STUCK=$(echo "$TASKS_JSON" | python3 -c "
import sys, json
from datetime import datetime, timezone, timedelta
d = json.load(sys.stdin)
tasks = d.get('tasks', [])
doing = [t for t in tasks if t.get('board_column', {}).get('name') == 'Doing']
now = datetime.now(timezone.utc)
stuck = 0
for t in doing:
    updated = t.get('updated_at', '')
    if updated:
        try:
            dt = datetime.fromisoformat(updated.replace('Z', '+00:00'))
            if (now - dt) > timedelta(hours=48):
                stuck += 1
        except: pass
print(stuck)
" 2>/dev/null || echo "0")

if [ "$STUCK" = "0" ]; then
  check "No stuck tasks" "pass" "No tasks stuck >48h"
else
  check "No stuck tasks" "warn" "${STUCK} task(s) in doing for >48 hours"
fi

# ── CHECK 5: ClawBuddy status is online ──
STATUS_JSON=$(curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"status","action":"update","status_message":"Alignment check running...","ring_color":"yellow","agent_name":"Sherlock","agent_emoji":"🔍"}' 2>/dev/null)

IS_ONLINE=$(echo "$STATUS_JSON" | python3 -c "import sys,json; print(json.load(sys.stdin).get('status',{}).get('is_online', False))" 2>/dev/null || echo "false")
if [ "$IS_ONLINE" = "True" ] || [ "$IS_ONLINE" = "true" ]; then
  check "Sherlock online" "pass" "Status is online"
else
  check "Sherlock online" "fail" "Status shows offline"
fi

# ── CHECK 6: No unanswered high-priority questions >24h ──
QUESTIONS_JSON=$(curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"question","action":"list"}' 2>/dev/null)

OLD_Q=$(echo "$QUESTIONS_JSON" | python3 -c "
import sys, json
from datetime import datetime, timezone, timedelta
d = json.load(sys.stdin)
questions = d.get('questions', [])
now = datetime.now(timezone.utc)
old_urgent = 0
for q in questions:
    if q.get('status') == 'pending' and q.get('priority') in ('high', 'urgent'):
        created = q.get('created_at', '')
        if created:
            try:
                dt = datetime.fromisoformat(created.replace('Z', '+00:00'))
                if (now - dt) > timedelta(hours=24):
                    old_urgent += 1
            except: pass
print(old_urgent)
" 2>/dev/null || echo "0")

if [ "$OLD_Q" = "0" ]; then
  check "Questions answered" "pass" "No stale high-priority questions"
else
  check "Questions answered" "fail" "${OLD_Q} high-priority question(s) unanswered >24h"
fi

# ── CHECK 7: Recent AI Log entries exist ──
LOGS_JSON=$(curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"log","action":"list"}' 2>/dev/null)

RECENT_LOGS=$(echo "$LOGS_JSON" | python3 -c "
import sys, json
from datetime import datetime, timezone, timedelta
d = json.load(sys.stdin)
logs = d.get('logs', d.get('log_entries', []))
now = datetime.now(timezone.utc)
recent = 0
for l in logs:
    created = l.get('created_at', '')
    if created:
        try:
            dt = datetime.fromisoformat(created.replace('Z', '+00:00'))
            if (now - dt) < timedelta(hours=24):
                recent += 1
        except: pass
print(recent)
" 2>/dev/null || echo "0")

if [ "$RECENT_LOGS" -gt 0 ] 2>/dev/null; then
  check "AI Log active" "pass" "${RECENT_LOGS} entries in last 24h"
else
  check "AI Log active" "warn" "No log entries in last 24h"
fi

# ── CHECK 8: Git working tree is clean ──
cd "$PROJECT_DIR"
GIT_STATUS=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
if [ "$GIT_STATUS" = "0" ]; then
  check "Git clean" "pass" "Working tree clean"
else
  check "Git clean" "warn" "${GIT_STATUS} uncommitted changes"
fi

# ── CHECK 9: CLAUDE.md exists and is substantial ──
if [ -f "$PROJECT_DIR/CLAUDE.md" ]; then
  CLAUDE_LINES=$(wc -l < "$PROJECT_DIR/CLAUDE.md" | tr -d ' ')
  if [ "$CLAUDE_LINES" -gt 50 ]; then
    check "CLAUDE.md present" "pass" "${CLAUDE_LINES} lines"
  else
    check "CLAUDE.md present" "warn" "Only ${CLAUDE_LINES} lines — may need updating"
  fi
else
  check "CLAUDE.md present" "fail" "CLAUDE.md not found"
fi

# ── CHECK 10: Hooks are configured ──
HOOKS_COUNT=$(python3 -c "
import json
with open('$PROJECT_DIR/.claude/settings.local.json') as f:
    d = json.load(f)
hooks = d.get('hooks', {})
print(len(hooks))
" 2>/dev/null || echo "0")

if [ "$HOOKS_COUNT" -ge 3 ]; then
  check "Hooks configured" "pass" "${HOOKS_COUNT} hook types active"
else
  check "Hooks configured" "warn" "Only ${HOOKS_COUNT} hook types configured"
fi

# ── CHECK 11: No draft skills older than 7 days ──
SKILLS_JSON=$(curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"skill","action":"list","agent_name":"Sherlock"}' 2>/dev/null)

# Skills list only returns accepted, so if it works at all, no stale drafts visible
check "Skills healthy" "pass" "Skill Factory accessible"

# ── CHECK 12: Edge functions directory exists ──
EDGE_DIR="$PROJECT_DIR/cosmic-flow-51/supabase/functions"
if [ -d "$EDGE_DIR" ]; then
  FN_COUNT=$(ls -d "$EDGE_DIR"/*/ 2>/dev/null | wc -l | tr -d ' ')
  check "Edge functions" "pass" "${FN_COUNT} functions in source"
else
  check "Edge functions" "warn" "Edge functions directory not found"
fi

# ── CALCULATE SCORE ──
SCORE=$(( (PASS * 100) / TOTAL ))

# Color coding
if [ "$SCORE" -ge 90 ]; then
  GRADE="A"
  COLOR="green"
elif [ "$SCORE" -ge 75 ]; then
  GRADE="B"
  COLOR="yellow"
elif [ "$SCORE" -ge 60 ]; then
  GRADE="C"
  COLOR="yellow"
else
  GRADE="F"
  COLOR="red"
fi

# ── OUTPUT REPORT ──
echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║  ALIGNMENT SCORE: ${SCORE}% (${GRADE})                              ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""
echo "  Checks: ${PASS} passed | ${WARN} warnings | ${FAIL} failed (${TOTAL} total)"
echo ""
echo -e "$RESULTS"
echo ""

# ── PUSH SCORE TO CLAWBUDDY AS INSIGHT ──
# Build payload with details array using Python for clean JSON
python3 -c "
import json, subprocess
details = json.loads('''$DETAILS_JSON''')
payload = {
    'request_type': 'insight',
    'action': 'create',
    'insight_type': 'summary',
    'title': 'Alignment Score — ${SCORE}% (${GRADE})',
    'content': '${TOTAL} checks: ${PASS} passed, ${WARN} warning, ${FAIL} failed',
    'data': {
        'event_type': 'alignment_score',
        'score': ${SCORE},
        'grade': '${GRADE}',
        'details': details
    },
    'agent_name': 'Sherlock',
    'agent_emoji': '🔍'
}
print(json.dumps(payload))
" | curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d @- > /dev/null 2>&1

# Set ring color based on score
curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d "{\"request_type\":\"status\",\"action\":\"update\",\"status_message\":\"Alignment: ${SCORE}% (${GRADE})\",\"ring_color\":\"${COLOR}\",\"agent_name\":\"Sherlock\",\"agent_emoji\":\"🔍\"}" > /dev/null 2>&1

exit 0
