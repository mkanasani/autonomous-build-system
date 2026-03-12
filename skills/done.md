# /done — Session Completion Protocol

## Trigger Phrases
- "done"
- "wrap up"
- "session complete"
- "close out"
- "end session"

## Description
Structured session shutdown with validation, reporting, memory persistence, and alignment scoring. Ensures nothing is lost between sessions.

---

## 8-Step Flow

```
VALIDATE → SYNC → AUDIT → REPORT → HEAL → COMMIT → LEARN → OFFLINE
   (1)      (2)    (3)     (4)      (5)    (6)      (7)     (8)
```

---

## Step 0 — Generate Run ID

If a `run_id` already exists from the current session (e.g., from `/autopilot`), carry it forward. Otherwise, generate a new one for this `/done` session:

```bash
RUN_ID=$(uuidgen | tr '[:upper:]' '[:lower:]')
```

**This run_id MUST be included in the `data` field of EVERY log, insight, and report API call for the remainder of this /done session.** This enables end-to-end tracing in the Command Center.

---

## Step 1 — VALIDATE (Check for Loose Ends)

1. **Run any pending builds/tests** that were part of the current work.

2. **Check for unsaved files** — verify all edits are written to disk.

3. **Check git status:**
   ```bash
   git status --porcelain
   ```

4. **Check ClawBuddy for tasks still in "doing":**
   ```json
   {"request_type": "task", "action": "list"}
   ```
   Any task in "doing" should either be moved to "done" (if complete) or updated with current progress.

5. **Log validation:**
   ```json
   {"request_type": "log", "action": "create", "category": "general", "message": "[SESSION END] Step 1: Validation. Git: clean/dirty. Tasks in doing: N. Pending builds: none/list.", "agent_name": "Sherlock", "agent_emoji": "🔍", "data": {"run_id": "<run_id>", "phase": "DONE_VALIDATE"}}
   ```

---

## Step 2 — SYNC (Persist State)

1. **Update STATUS.md** with:
   - What was accomplished this session (specific, not vague)
   - Current state of in-progress work
   - What should be done next session
   - Any blockers or pending questions
   - Date/time stamp

2. **Format:**
   ```markdown
   # STATUS.md — Last Updated: YYYY-MM-DD HH:MM

   ## This Session
   - <what was done>

   ## Current State
   - <where things stand>

   ## Next Steps
   - <what to do next>

   ## Blockers
   - <any pending items>
   ```

---

## Step 3 — AUDIT (Alignment Check)

1. **Run the alignment scoring system:**
   ```bash
   bash .claude/hooks/alignment-check.sh
   ```

2. **Review the score and failing checks.**

3. **Log the score:**
   ```json
   {"request_type": "log", "action": "create", "category": "observation", "message": "[SESSION END] Step 3: Alignment score: X% (grade). Passed: N, Warnings: N, Failed: N.", "agent_name": "Sherlock", "agent_emoji": "🔍", "data": {"run_id": "<run_id>", "phase": "DONE_AUDIT"}}
   ```

---

## Step 4 — REPORT (Document the Session)

1. **Generate session report → ClawBuddy Reports:**
   ```json
   {
     "request_type": "report",
     "action": "create",
     "report_type": "insight",
     "title": "Session Report — YYYY-MM-DD",
     "html_content": "<h1>Session Report</h1><h2>Completed</h2><ul><li>...</li></ul><h2>In Progress</h2><ul><li>...</li></ul><h2>Decisions Made</h2><ul><li>...</li></ul><h2>Alignment Score</h2><p>X% (grade)</p><h2>Next Steps</h2><ul><li>...</li></ul>",
     "agent_name": "Sherlock",
     "agent_emoji": "🔍",
     "data": {"run_id": "<run_id>", "phase": "DONE_REPORT"}
   }
   ```

---

## Step 5 — HEAL (Auto-Fix Misalignment)

If alignment score is below 80%, attempt automatic fixes:

| Issue | Auto-Fix |
|---|---|
| Stale STATUS.md | Already updated in Step 2 |
| Unassigned doing tasks | Assign Sherlock + Mani to each |
| Tasks stuck >48h | Add comment asking if still relevant |
| No recent logs | Current session logs cover this |
| Uncommitted changes | List them for the commit step |

After fixes, re-run alignment check to see if score improved.

---

## Step 6 — COMMIT (Save to Git)

1. **If there are uncommitted changes**, review them:
   ```bash
   git diff --stat
   ```

2. **Stage and commit with alignment score in message:**
   ```bash
   git add -A
   git commit -m "Session complete — Alignment: X% (grade)

   <brief summary of changes>

   Co-Authored-By: Claude Opus 4.6 <noreply@anthropic.com>"
   ```

3. **Do NOT push unless Mani explicitly asks.** Only commit locally.

---

## Step 7 — LEARN (Extract & Persist Knowledge)

1. **Review what was done this session** — identify any:
   - New API patterns or gotchas
   - Architecture decisions
   - Workflow improvements
   - Bugs found and their root causes

2. **Submit valuable learnings to Cognitive Memory:**
   ```json
   {"request_type": "memory", "action": "submit", "content": "<learning>", "category": "technical", "agent_name": "Sherlock"}
   ```

3. **Only submit things that would be useful in future sessions.** Don't log noise.

---

## Step 8 — OFFLINE (Sign Off)

0. **Emit `run_end` if an active run exists:**
   If a `run_id` exists for the current session (from `/autopilot` or generated in Step 0), emit a `run_end` event to close the run cleanly:
   ```json
   {"request_type":"log","action":"create","category":"general","message":"Run ended: session_close.",
    "agent_name":"Sherlock","agent_emoji":"🔍",
    "data":{"event_type":"run_end","run_id":"<run_id>","task_id":"<task_id>",
     "outcome":"session_close"}}
   ```
   > This prevents the pg_cron watchdog from flagging the run as stale after the session ends.

1. **Set Sherlock offline:**
   ```json
   {"request_type": "status", "action": "update", "is_online": false, "status_message": "Session complete. Alignment: X%.", "ring_color": "gray", "agent_name": "Sherlock", "agent_emoji": "🔍"}
   ```

2. **Final log entry:**
   ```json
   {"request_type": "log", "action": "create", "category": "general", "message": "[SESSION END] Complete. Alignment: X%. Report filed. STATUS.md updated. N commits. Ready for next session.", "agent_name": "Sherlock", "agent_emoji": "🔍", "data": {"run_id": "<run_id>", "phase": "DONE_OFFLINE"}}
   ```

3. **Output to terminal:**
   ```
   ═══ SESSION COMPLETE ═══
   Duration: ~Xh
   Tasks completed: N
   Alignment: X% (grade)
   Report: Filed to ClawBuddy
   STATUS.md: Updated
   Git: N commits
   Sherlock: Offline
   ═══════════════════════
   ```

---

## Rules

1. **Never skip steps.** The structure ensures nothing falls through the cracks.
2. **STATUS.md is sacred.** It's the bridge between sessions. Update it thoroughly.
3. **Don't push to git** unless explicitly asked. Commit locally only.
4. **Only submit meaningful learnings** to Cognitive Memory. No noise.
5. **If alignment is below 60%**, flag it prominently and offer to fix issues before signing off.
