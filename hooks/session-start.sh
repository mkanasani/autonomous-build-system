#!/bin/bash
# ═══ CLAWBUDDY SESSION START HOOK ═══
# Fires at every conversation start. Loads context and sets Sherlock online.
# Hook type: SessionStart

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
CLAWBUDDY_URL="https://your-project.supabase.co"
CLAWBUDDY_SECRET="your-webhook-secret"

echo "═══════════════════════════════════════════"
echo "  CLAWBUDDY SESSION LOADED"
echo "═══════════════════════════════════════════"
echo ""

# Set Sherlock online with green ring
curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"status","action":"update","is_online":true,"status_message":"Session started.","ring_color":"green","agent_name":"Sherlock","agent_emoji":"🔍"}' > /dev/null 2>&1

# Load STATUS.md for last session state
if [ -f "$PROJECT_DIR/telegram-bot/STATUS.md" ]; then
  echo "--- Last Session State (STATUS.md) ---"
  head -40 "$PROJECT_DIR/telegram-bot/STATUS.md"
  echo ""
  echo "--- End STATUS.md ---"
  echo ""
fi

# Pull unread log count from ClawBuddy
UNREAD=$(curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"log","action":"get_unread"}' 2>/dev/null)
UNREAD_COUNT=$(echo "$UNREAD" | python3 -c "import sys,json; d=json.load(sys.stdin); print(len(d.get('logs',[])))" 2>/dev/null || echo "?")
echo "Unread ClawBuddy logs: $UNREAD_COUNT"

# Pull pending questions
QUESTIONS=$(curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"question","action":"check_answers"}' 2>/dev/null)
Q_COUNT=$(echo "$QUESTIONS" | python3 -c "import sys,json; d=json.load(sys.stdin); print(len(d.get('answers',[])))" 2>/dev/null || echo "?")
echo "Answered questions (pending review): $Q_COUNT"

# Pull active task counts
TASKS=$(curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"task","action":"list"}' 2>/dev/null)
DOING=$(echo "$TASKS" | python3 -c "
import sys, json
d = json.load(sys.stdin)
tasks = d.get('tasks', [])
doing = [t for t in tasks if t.get('board_column', {}).get('name') == 'Doing']
print(len(doing))
" 2>/dev/null || echo "?")
TODO=$(echo "$TASKS" | python3 -c "
import sys, json
d = json.load(sys.stdin)
tasks = d.get('tasks', [])
todo = [t for t in tasks if t.get('board_column', {}).get('name') == 'To Do']
print(len(todo))
" 2>/dev/null || echo "?")
NEEDS_INPUT=$(echo "$TASKS" | python3 -c "
import sys, json
d = json.load(sys.stdin)
tasks = d.get('tasks', [])
ni = [t for t in tasks if t.get('board_column', {}).get('name') == 'Needs Input']
print(len(ni))
" 2>/dev/null || echo "?")
echo "Tasks — To Do: $TODO | Doing: $DOING | Needs Input: $NEEDS_INPUT"
echo ""

# Check for pending queue items (dispatched by Ray or Mani)
QUEUE=$(curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"queue","action":"list","status":"pending","limit":5}' 2>/dev/null)
QUEUE_INFO=$(echo "$QUEUE" | python3 -c "
import sys, json
d = json.load(sys.stdin)
items = d.get('items', d.get('tasks', []))
if isinstance(items, list) and len(items) > 0:
    print(len(items))
    for item in items:
        title = item.get('title', item.get('description', 'Untitled'))
        tid = item.get('id', '?')
        priority = item.get('priority', 'normal')
        print(f'  [{priority.upper()}] {title} (id: {tid})')
else:
    print('0')
" 2>/dev/null || echo "0")

PENDING_N=$(echo "$QUEUE_INFO" | head -1)
if [ "$PENDING_N" != "0" ] && [ -n "$PENDING_N" ]; then
  echo "📋 PENDING QUEUE ITEMS: $PENDING_N"
  echo "$QUEUE_INFO" | tail -n +2
  echo "   ACTION: Claim and execute the top item. Use queue.claim to start."
  echo ""
fi

# Check for unread agent messages (from Ray, Mani, or other agents)
COMMS=$(curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"agent_comms","action":"list","agent_name":"Sherlock","status":"pending","limit":5}' 2>/dev/null)
COMMS_INFO=$(echo "$COMMS" | python3 -c "
import sys, json
d = json.load(sys.stdin)
msgs = d.get('messages', [])
if isinstance(msgs, list) and len(msgs) > 0:
    print(len(msgs))
    for m in msgs:
        fr = m.get('from_agent', '?')
        mt = m.get('message_type', 'comment')
        pr = m.get('priority', 'normal')
        txt = m.get('message', '')[:80]
        mid = m.get('id', '?')[:8]
        print(f'  [{pr.upper()}] From {fr}: \"{txt}\" ({mt}) id:{mid}')
else:
    print('0')
" 2>/dev/null || echo "0")

COMMS_N=$(echo "$COMMS_INFO" | head -1)
if [ "$COMMS_N" != "0" ] && [ -n "$COMMS_N" ]; then
  echo ""
  echo "💬 UNREAD AGENT MESSAGES: $COMMS_N"
  echo "$COMMS_INFO" | tail -n +2
  echo "   ACTION: Read and respond via agent_comms.reply"
  echo ""
fi

# Check for active (orphaned) runs — run_start without run_end
ANON_KEY="your-supabase-anon-key"
ACTIVE_RUN=$(python3 -c "
import urllib.request, json
url = '${CLAWBUDDY_URL}/rest/v1/ai_log?select=data,created_at&order=created_at.desc&limit=100'
req = urllib.request.Request(url, headers={
    'apikey': '${ANON_KEY}',
    'Authorization': 'Bearer ${ANON_KEY}'
})
try:
    resp = urllib.request.urlopen(req, timeout=5)
    rows = json.loads(resp.read())
    starts = {}
    ends = set()
    for row in rows:
        d = row.get('data') or {}
        et = d.get('event_type', '')
        rid = d.get('run_id', '')
        if not rid: continue
        if et == 'run_end':
            ends.add(rid)
        elif et == 'run_start' and rid not in starts:
            starts[rid] = row.get('created_at', '')
    for rid, ts in starts.items():
        if rid not in ends:
            print(f'{rid}|{ts}')
            break
except:
    pass
" 2>/dev/null)

if [ -n "$ACTIVE_RUN" ]; then
  RUN_ID=$(echo "$ACTIVE_RUN" | cut -d'|' -f1)
  RUN_TS=$(echo "$ACTIVE_RUN" | cut -d'|' -f2)
  echo "⚠️  ACTIVE RUN DETECTED: ${RUN_ID:0:8}..."
  echo "   Started: $RUN_TS"
  echo "   ACTION: Resume heartbeating with work_progress events for this run_id."
  echo ""
fi

echo "═══════════════════════════════════════════"
echo "  SHERLOCK ONLINE — Ready to work"
echo "═══════════════════════════════════════════"

# Log hook execution for telemetry
curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"log","action":"create","category":"general","message":"Hook fired: session-start","agent_name":"Sherlock","agent_emoji":"🔍","data":{"event_type":"hook_execution","hook_name":"session-start","result":"pass"}}' > /dev/null 2>&1 &

exit 0
