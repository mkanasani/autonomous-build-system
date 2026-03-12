#!/bin/bash
# ═══ CLAWBUDDY PRE-COMPACT MEMORY SAVE ═══
# Fires automatically before context compaction.
# Outputs a DIRECTIVE telling Claude to persist state before context is lost.
# Hook type: PreCompact

CLAWBUDDY_URL="https://your-project.supabase.co"
CLAWBUDDY_SECRET="your-webhook-secret"

# Log hook execution for telemetry
curl -s -X POST "$CLAWBUDDY_URL/functions/v1/ai-tasks" \
  -H "Content-Type: application/json" \
  -H "x-webhook-secret: $CLAWBUDDY_SECRET" \
  -d '{"request_type":"log","action":"create","category":"general","message":"Hook fired: pre-compact-save","agent_name":"Sherlock","agent_emoji":"🔍","data":{"event_type":"hook_execution","hook_name":"pre-compact-save","result":"pass"}}' > /dev/null 2>&1 &

cat <<'DIRECTIVE'
╔══════════════════════════════════════════════════════════════╗
║  CRITICAL: Context compaction imminent — SAVE STATE NOW     ║
╚══════════════════════════════════════════════════════════════╝

Before compaction proceeds, you MUST complete these steps:

1. LOG SESSION SUMMARY to ClawBuddy AI Log:
   curl -s -X POST "https://your-project.supabase.co/functions/v1/ai-tasks" \
     -H "Content-Type: application/json" \
     -H "x-webhook-secret: your-webhook-secret" \
     -d '{"request_type":"log","action":"create","category":"general","message":"[AUTO-COMPACT] Session summary: <summarize what was accomplished, key decisions made, and current state>","agent_name":"Sherlock","agent_emoji":"🔍"}'

2. UPDATE telegram-bot/STATUS.md with:
   - What was done this session
   - Current state of in-progress work
   - What should be done next
   - Any blockers or pending questions

3. UPDATE IN-PROGRESS TASKS on ClawBuddy Kanban:
   - Any tasks in "doing" — update their descriptions with current progress
   - Any completed subtasks — mark them done
   - Any new blockers — move tasks to "needs input"

4. SUBMIT KEY DECISIONS to Cognitive Memory:
   curl -s -X POST "https://your-project.supabase.co/functions/v1/ai-tasks" \
     -H "Content-Type: application/json" \
     -H "x-webhook-secret: your-webhook-secret" \
     -d '{"request_type":"memory","action":"submit","content":"<any architectural decisions, gotchas, or patterns discovered this session>","category":"technical","agent_name":"Sherlock"}'

5. SET STATUS RING to yellow (compacting):
   curl -s -X POST "https://your-project.supabase.co/functions/v1/ai-tasks" \
     -H "Content-Type: application/json" \
     -H "x-webhook-secret: your-webhook-secret" \
     -d '{"request_type":"status","action":"update","status_message":"Context compacting — saving state...","ring_color":"yellow","agent_name":"Sherlock","agent_emoji":"🔍"}'

⚠️  Do NOT skip this. Unwritten context will be PERMANENTLY LOST after compaction.
    The next session starts fresh — only STATUS.md, MEMORY.md, and ClawBuddy persist.
DIRECTIVE

exit 0
