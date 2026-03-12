# /autopilot — Autonomous Agency Build Loop

## Trigger Phrases
- "autopilot"
- "build this autonomously"
- "ship it end to end"
- "full build loop"
- "autonomous build"

## Description
The crown jewel. An 8-phase autonomous loop for building, validating, and reporting on agency client deliverables. Every step is logged to ClawBuddy so Mani can see progress in real time.

**Key rule:** /autopilot NEVER deploys to production without approval. It builds, validates, and reports — then asks for deploy approval via ClawBuddy Questions.

---

## 8-Phase Flow

```
CONTEXT → PLAN → TASK BOARD → BUILD → VALIDATE → HEAL → REPORT → CLOSE
  (1)      (2)      (3)        (4)      (5)       (6)     (7)     (8)
```

---

## Phase 1 — CONTEXT (Read the Room)

Before writing a single line of code, load ALL available context:

0. **Generate run_id for this session:**
   ```bash
   RUN_ID=$(uuidgen | tr '[:upper:]' '[:lower:]')
   ```
   **This run_id MUST be included in the `data` field of EVERY log, insight, and report API call for the remainder of this autopilot session.** This enables end-to-end tracing in the Command Center.

   **Emit `run_start` event immediately after generating run_id:**
   ```json
   {"request_type":"log","action":"create","category":"general","message":"Run started.",
    "agent_name":"Sherlock","agent_emoji":"🔍",
    "data":{"event_type":"run_start","run_id":"<run_id>","task_id":"pending","agent_name":"Sherlock"}}
   ```
   > This marks the beginning of a trackable run in the Command Center. The pg_cron watchdog will monitor this run for heartbeat gaps.

1. **Read project files:**
   - `CLAUDE.md` — project structure, API reference, operating principles
   - `telegram-bot/STATUS.md` — last session state and what's next
   - Any relevant docs in the project (schemas, readmes, API docs)

2. **Pull ClawBuddy state:**
   ```json
   {"request_type": "task", "action": "list"}
   ```
   Check what's in "doing", "to do", and "needs input".

3. **Check for answered questions:**
   ```json
   {"request_type": "question", "action": "check_answers"}
   ```

4. **Check unread logs for previous session context:**
   ```json
   {"request_type": "log", "action": "get_unread"}
   ```

5. **Check queue for dispatched work:**
   ```json
   {"request_type": "queue", "action": "list", "status": "pending", "limit": 5}
   ```
   If pending items exist, claim the top one:
   ```json
   {"request_type": "queue", "action": "claim", "task_id": "<queue_item_id>"}
   ```
   Use the claimed item's title/description as the task for this autopilot run. Create the corresponding Kanban task in Phase 3. Log the pickup:
   ```json
   {"request_type": "log", "action": "create", "category": "general", "message": "Dispatch claimed: <title>. Dispatched by: <dispatcher>.",
    "agent_name": "Sherlock", "agent_emoji": "🔍",
    "data": {"event_type": "dispatch_claimed", "run_id": "<run_id>", "queue_item_id": "<id>", "dispatcher": "<who dispatched>"}}
   ```

6. **Set status to working:**
   ```json
   {"request_type": "status", "action": "update", "status_message": "Autopilot: Phase 1 — Loading context...", "ring_color": "green", "agent_name": "Sherlock", "agent_emoji": "🔍"}
   ```

7. **If external services are involved** (APIs, third-party tools), research them first. Never build against an API you haven't read the docs for.

8. **Log what you found:**
   ```json
   {"request_type": "log", "action": "create", "category": "observation", "message": "Autopilot Phase 1: Context loaded. Found X tasks in doing, Y in todo. Last session: <summary>. Building: <what>", "agent_name": "Sherlock", "agent_emoji": "🔍", "data": {"run_id": "<run_id>", "phase": "CONTEXT"}}
   ```

---

## Phase 2 — PLAN (Think Before You Build)

1. **Create implementation plan** based on what was requested and what context revealed.

2. **Break into discrete subtasks** — each one should be completable and verifiable independently.

3. **Identify dependencies** — what needs to happen before what.

4. **Identify validation gates** — what will prove each piece works:
   - Code changes: build + lint + typecheck
   - Edge functions: `supabase functions deploy --dry-run`
   - Frontend: `npm run build`
   - API integrations: test endpoint with curl
   - Data operations: verify records exist after write

5. **Log the plan:**
   ```json
   {"request_type": "log", "action": "create", "category": "general", "message": "Autopilot Phase 2: Plan created. N subtasks. Key risk: <risk>. Validation: <gates>.", "agent_name": "Sherlock", "agent_emoji": "🔍", "data": {"run_id": "<run_id>", "phase": "PLAN"}}
   ```

---

## Phase 3 — TASK BOARD (Make It Visible)

1. **Create the main task on ClawBuddy Kanban:**
   ```json
   {"request_type": "task", "action": "create", "title": "<descriptive title>", "description": "<what's being built and why>", "column": "doing"}
   ```

2. **Assign yourself + Mani:**
   ```json
   {"request_type": "assignee", "action": "assign", "task_id": "<task_id>", "names": ["Sherlock", "Mani Kanasani"]}
   ```
   > ⚠️ NEVER skip this step. Every task MUST have assignees.

3. **Create subtasks for each planned step:**
   ```json
   {"request_type": "subtask", "action": "create", "task_id": "<task_id>", "title": "Step 1: <description>", "completed": false}
   ```

4. **Log "Starting build":**
   ```json
   {"request_type": "log", "action": "create", "category": "general", "message": "Autopilot Phase 3: Task board set up. Main task: <id>. N subtasks created. Starting build.", "agent_name": "Sherlock", "agent_emoji": "🔍", "data": {"run_id": "<run_id>", "phase": "TASK_BOARD", "task_id": "<task_id>"}}
   ```

---

## Phase 4 — BUILD (Execute the Plan)

1. **Update status:**
   ```json
   {"request_type": "status", "action": "update", "status_message": "Autopilot: Building — <current step>", "ring_color": "green", "agent_name": "Sherlock", "agent_emoji": "🔍"}
   ```

2. **Execute each step of the plan.** Follow the order from Phase 2.

3. **Log at every major step** (minimum 3 logs during build):
   ```json
   {"request_type": "log", "action": "create", "category": "observation", "message": "Autopilot Build: <what was just completed>. <any notable finding>.", "agent_name": "Sherlock", "agent_emoji": "🔍", "data": {"run_id": "<run_id>", "phase": "BUILD"}}
   ```

4. **Mark subtasks complete as you go:**
   ```json
   {"request_type": "subtask", "action": "update", "subtask_id": "<id>", "completed": true}
   ```

5. **Progress heartbeat (MANDATORY):** Every 5 minutes during active work, publish a `work_progress` event. After each major step, check elapsed time since last heartbeat. If 5+ minutes have passed, publish before continuing:
   ```json
   {"request_type":"log","action":"create","category":"observation",
    "message":"Progress: 40% complete. Building edge function handlers.",
    "agent_name":"Sherlock","agent_emoji":"🔍",
    "data":{"event_type":"work_progress","run_id":"<run_id>","task_id":"<task_id>",
     "phase":"BUILD","percent_complete":40,"current_action":"Building edge function handlers",
     "blockers":[],"eta_minutes":25}}
   ```
   > The pg_cron watchdog will flag runs that go silent for >10 minutes with a `stale_progress` alert visible on the dashboard. Heartbeats keep your run green.

6. **If blocked — ask, don't guess:**
   ```json
   {"request_type": "question", "action": "ask", "question_type": "question", "priority": "high", "question": "<specific question about the blocker>", "agent_name": "Sherlock", "agent_emoji": "🔍"}
   ```
   Move task to "needs input" and STOP building. Wait for answer.

---

## Phase 5 — VALIDATE (Prove It Works)

Run validation gates based on what was built:

| What was built | Validation gate |
|---|---|
| TypeScript code | `npx tsc --noEmit` |
| Edge function | `supabase functions deploy <name> --dry-run` |
| Frontend component | `npm run build` in clawbuddy-kit |
| API integration | curl test endpoint |
| Database changes | Query to verify data |
| Python scripts | `python3 -c "import <module>"` |

1. **Run ALL applicable validation gates.**

2. **Log results:**
   ```json
   {"request_type": "log", "action": "create", "category": "observation", "message": "Autopilot Phase 5: Validation results — <gate1>: PASS/FAIL, <gate2>: PASS/FAIL", "agent_name": "Sherlock", "agent_emoji": "🔍", "data": {"run_id": "<run_id>", "phase": "VALIDATE"}}
   ```

3. **Decision:**
   - If ALL gates pass → Skip to **Phase 7 (Report)**
   - If ANY gate fails → Go to **Phase 6 (Heal)**

---

## Phase 6 — HEAL (Self-Healing Loop)

**Maximum 5 attempts.** After 5 failures, stop and escalate.

For each attempt:

1. **Read the full error** — don't skim. Copy the exact error message.

2. **Check known patterns:**
   - Read MEMORY.md for known gotchas
   - Check CLAUDE.md for API quirks
   - Search codebase for similar patterns that work

3. **Fix the issue** — apply the fix.

4. **Re-run ONLY the failed validation gate** (not all gates).

5. **Log each attempt:**
   ```json
   {"request_type": "log", "action": "create", "category": "observation", "message": "Autopilot Heal: Attempt N/5. Error: <error>. Fix: <what was changed>. Result: PASS/FAIL", "agent_name": "Sherlock", "agent_emoji": "🔍", "data": {"run_id": "<run_id>", "phase": "HEAL", "attempt": N}}
   ```

6. **If attempt 5 fails:**
   - Move task to "needs input"
   - Post question to ClawBuddy with the error details
   - Set ring to red
   - **Emit `run_end` with outcome "failed":**
     ```json
     {"request_type":"log","action":"create","category":"general","message":"Run ended: failed after 5 heal attempts.",
      "agent_name":"Sherlock","agent_emoji":"🔍",
      "data":{"event_type":"run_end","run_id":"<run_id>","task_id":"<task_id>",
       "outcome":"failed","reason":"5 heal attempts exhausted"}}
     ```
   - **STOP** — do not continue building
   ```json
   {"request_type": "question", "action": "ask", "question_type": "question", "priority": "urgent", "question": "Autopilot BLOCKED after 5 heal attempts. Error: <error>. Attempted fixes: <list>. Need human intervention.", "agent_name": "Sherlock", "agent_emoji": "🔍"}
   ```
   ```json
   {"request_type": "status", "action": "update", "status_message": "Autopilot: BLOCKED — needs human intervention", "ring_color": "red", "agent_name": "Sherlock", "agent_emoji": "🔍"}
   ```

---

## Phase 7 — REPORT (Document Everything)

1. **Generate HTML execution report:**
   ```json
   {
     "request_type": "report",
     "action": "create",
     "report_type": "insight",
     "title": "Autopilot Report: <task title>",
     "html_content": "<h1>Autopilot Execution Report</h1><h2>Summary</h2><p>...</p><h2>What Was Built</h2><ul><li>...</li></ul><h2>Validation Results</h2><table>...</table><h2>Files Changed</h2><ul><li>...</li></ul><h2>Metrics</h2><ul><li>Subtasks: N/N completed</li><li>Heal attempts: N</li><li>Logs created: N</li><li>Run ID: <run_id></li></ul>",
     "agent_name": "Sherlock",
     "agent_emoji": "🔍",
     "data": {"run_id": "<run_id>", "phase": "REPORT"}
   }
   ```

2. **Create insight card with metrics:**
   ```json
   {
     "request_type": "insight",
     "action": "create",
     "insight_type": "summary",
     "title": "Build Complete: <task title>",
     "content": "<brief summary of what was built and results>",
     "data": {
       "event_type": "build_summary",
       "run_id": "<run_id>",
       "phase": "REPORT",
       "task_id": "<task_id>",
       "subtasks_completed": "N/N",
       "heal_attempts": 0,
       "validation_gates": "all passed",
       "files_changed": N
     },
     "agent_name": "Sherlock",
     "agent_emoji": "🔍"
   }
   ```

3. **Extract learnings → submit to Cognitive Memory:**
   ```json
   {
     "request_type": "memory",
     "action": "submit",
     "content": "<any new patterns, gotchas, or decisions discovered during this build>",
     "category": "technical",
     "agent_name": "Sherlock"
   }
   ```

4. **Move task to "done":**
   ```json
   {"request_type": "task", "action": "update", "task_id": "<task_id>", "column": "done"}
   ```

5. **Log completion:**
   ```json
   {"request_type": "log", "action": "create", "category": "general", "message": "Autopilot Phase 7: Build complete. Task moved to done. Report filed. N files changed, all validations passed.", "agent_name": "Sherlock", "agent_emoji": "🔍", "data": {"run_id": "<run_id>", "phase": "REPORT"}}
   ```

---

## Phase 8 — CLOSE (Clean Up and Score)

0. **Emit `run_end` event:**
   ```json
   {"request_type":"log","action":"create","category":"general","message":"Run ended: completed.",
    "agent_name":"Sherlock","agent_emoji":"🔍",
    "data":{"event_type":"run_end","run_id":"<run_id>","task_id":"<task_id>",
     "outcome":"completed","phases_completed":8,"total_phases":8}}
   ```

1. **Update STATUS.md** with what was built and what's next.

2. **Run alignment check:**
   ```bash
   bash .claude/hooks/alignment-check.sh
   ```

3. **Set status ring to green:**
   ```json
   {"request_type": "status", "action": "update", "status_message": "Autopilot complete. Alignment: X%.", "ring_color": "green", "agent_name": "Sherlock", "agent_emoji": "🔍"}
   ```

4. **Output to terminal:**
   ```
   ═══ AUTOPILOT COMPLETE ═══
   Task: <title>
   Result: <pass/fail>
   Files changed: N
   Validation: All gates passed
   Alignment: X% (grade)
   Report: Filed to ClawBuddy Reports
   ═══════════════════════════
   ```

5. **If deployment is needed**, ask for approval via ClawBuddy Questions:
   ```json
   {"request_type": "question", "action": "ask", "question_type": "approval", "priority": "high", "question": "Autopilot build complete and validated. Ready to deploy <what> to <where>. Approve?", "agent_name": "Sherlock", "agent_emoji": "🔍"}
   ```
   **NEVER deploy without explicit approval.**

---

## Rules

1. **Never skip phases.** Even if the task seems simple, go through all 8 phases. The structure is the value.
2. **Never deploy to production without approval.** Autopilot builds, validates, and reports. Deployment requires human approval.
3. **Log at minimum 5 times per autopilot run** (context, plan, build start, validation, completion).
4. **Every task gets assignees.** Always include both Sherlock and Mani Kanasani.
5. **If blocked more than 5 heal attempts, STOP.** Post question and wait.
6. **Update status ring throughout.** Green = working, yellow = thinking/waiting, red = blocked.
7. **The dashboard should tell the full story.** If Mani opens ClawBuddy mid-autopilot, he should see exactly what's happening from the board, logs, and status.
