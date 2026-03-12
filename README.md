# Autonomous Build System for Claude Code

An 8-phase autonomous build loop, dispatch system, and real-time Command Center UI — built for Claude Code agents that manage themselves.

This system turns Claude Code from a reactive assistant into an **autonomous software engineer** that plans, builds, validates, self-heals, and reports — all while making every step visible on a live dashboard.

---

## What's Inside

```
autonomous-build-system/
├── skills/                    # Claude Code slash commands
│   ├── autopilot.md           # /autopilot — 8-phase autonomous build loop
│   └── done.md                # /done — Session completion protocol
├── hooks/                     # Shell scripts fired on Claude Code events
│   ├── session-start.sh       # SessionStart — loads context, sets agent online
│   ├── alignment-check.sh     # Runs 12 health checks, produces alignment score
│   ├── pre-compact-save.sh    # PreCompact — saves state before context compaction
│   └── command-guard.sh       # PreToolUse:Bash — blocks destructive commands
├── commands/                  # Quick-reference command docs
│   └── alignment.md           # /alignment command reference
├── docs/                      # Architecture & operational docs
│   ├── autonomous-orchestration.md  # Multi-agent dispatch & coordination
│   └── self-evolution-rules.md      # How the agent improves its own config
└── frontend/                  # React Command Center dashboard
    ├── components/
    │   ├── CommandCenterPage.tsx     # Main page with 7 tabs
    │   └── command-center/          # All dashboard components
    │       ├── CommandDeck.tsx       # Main dashboard: KPIs, pipeline, activity
    │       ├── AlignmentGauge.tsx    # Circular alignment score gauge
    │       ├── animated/            # Animated pipeline + council theater
    │       ├── council/             # Multi-agent debate UI
    │       ├── AgentProfiles.tsx     # Agent cards with status/freshness
    │       ├── AgentCommsTab.tsx     # Inter-agent messaging
    │       ├── OrchestrationTab.tsx  # Dispatch queue + run history
    │       ├── SessionIntel.tsx      # Build history with expandable runs
    │       └── Guardrails.tsx       # Safety hooks + deployment rules
    ├── hooks/                 # React hooks (TanStack Query + Supabase)
    │   ├── useActiveAutopilot.ts    # Real-time autopilot phase tracking
    │   ├── useBuildHistory.ts       # Build history from insights table
    │   ├── useCommandCenterStats.ts # Task counts by column
    │   ├── useCommandCenterAgents.ts # Agent status with freshness decay
    │   ├── useCommandCenterLog.ts   # Activity feed
    │   ├── useCommandCenterAlerts.ts # Toast notifications on state changes
    │   ├── useCommandCenterSkills.ts # Skills inventory
    │   ├── useAgentComms.ts         # Agent-to-agent messaging
    │   └── useCouncil.ts            # Council debate sessions
    ├── types/
    │   └── command-center.ts        # All TypeScript interfaces
    └── data/
        └── command-center-data.ts   # Static config, mock data, color maps
```

---

## The 8-Phase Autonomous Build Loop (`/autopilot`)

```
CONTEXT → PLAN → TASK BOARD → BUILD → VALIDATE → HEAL → REPORT → CLOSE
  (1)      (2)      (3)        (4)      (5)       (6)     (7)     (8)
```

| Phase | What Happens |
|-------|-------------|
| **1. CONTEXT** | Loads project state, pulls tasks/logs/questions from dashboard, checks dispatch queue, generates run_id for tracing |
| **2. PLAN** | Creates implementation plan with discrete subtasks, identifies dependencies and validation gates |
| **3. TASK BOARD** | Creates Kanban task, assigns agent + user, creates subtasks — all visible on dashboard |
| **4. BUILD** | Executes the plan step by step. Logs at every major step. Publishes progress heartbeats every 5 min. Marks subtasks complete as it goes |
| **5. VALIDATE** | Runs validation gates: TypeScript typecheck, dry-run deploys, build checks, API tests, data verification |
| **6. HEAL** | Self-healing loop (max 5 attempts). Reads error, checks known patterns, applies fix, re-validates. Escalates if all 5 fail |
| **7. REPORT** | Generates HTML execution report, creates insight card with metrics, extracts learnings to cognitive memory, moves task to done |
| **8. CLOSE** | Emits run_end event, updates STATUS.md, runs alignment check, sets status to green, asks for deploy approval if needed |

**Key rule:** `/autopilot` NEVER deploys to production without explicit human approval.

---

## Dispatch System (Multi-Agent Coordination)

A coordinator agent (e.g., "Ray") can dispatch work to an executor agent (e.g., "Sherlock") via a queue system:

1. **Coordinator** creates a queue item with a structured brief (task + requirements + environment + deliverables)
2. **Executor's** session-start hook detects pending queue items automatically
3. **Executor** claims the item and runs `/autopilot` to build it
4. Full lifecycle is traced via `run_id` across all logs, insights, and reports

The Command Center shows dispatches in real time: who dispatched what, who claimed it, current phase, progress %, ETA, and blockers.

---

## Hooks (Session Intelligence)

| Hook | Event | Purpose |
|------|-------|---------|
| `session-start.sh` | SessionStart | Loads STATUS.md, pulls task counts, checks queue for dispatched work, checks agent messages, detects orphaned runs |
| `alignment-check.sh` | Manual / /done | Runs 12 health checks, produces 0-100% score with letter grade (A/B/C/F), pushes result to dashboard |
| `pre-compact-save.sh` | PreCompact | Forces Claude Code to save state (STATUS.md, logs, memory) before context window compaction |
| `command-guard.sh` | PreToolUse:Bash | Blocks destructive commands (rm -rf /, force push, db reset, .env deletion) |

### Alignment Checks (12 total)
1. STATUS.md freshness (< 24h)
2. MEMORY.md content (> 20 lines)
3. All "doing" tasks have assignees
4. No tasks stuck in "doing" > 48h
5. Agent status is online
6. No unanswered high-priority questions > 24h
7. Recent AI log entries exist
8. Git working tree is clean
9. CLAUDE.md exists and is substantial
10. Hooks are configured (>= 3 types)
11. Skills factory is accessible
12. Edge functions directory exists

---

## Command Center UI

A React dashboard with 7 tabs for monitoring autonomous agent operations:

### Tabs
1. **Command Deck** — KPI cards (task counts), agent status grid, animated 8-phase pipeline, activity feed, alignment gauge, skills overview
2. **Agent Profiles** — Agent cards with real-time status, freshness indicators (< 2 min = fresh, 2-10 min = stale, > 10 min = dead)
3. **Agent Comms** — Inter-agent messaging with threading, priorities, and unread badges
4. **Council** — Structured multi-agent debates with turn limits and message caps per participant
5. **Orchestration** — Active dispatches, run history timeline, queue panel
6. **Work History** — Build history table with phase dots, duration, heal attempts, alignment scores
7. **Safety** — Hooks config, deployment rules, command guard, self-evolution log

### Key Features
- **Animated Pipeline**: Real-time visualization of current autopilot phase with animated dots
- **Freshness Decay**: Agent status automatically degrades (green → yellow → gray) based on last heartbeat
- **Run Tracing**: Click any build history row to see full lifecycle (all logs/events for that run_id)
- **Progress Heartbeats**: Agents publish progress every 5-8 min; pg_cron watchdog flags >10 min silence
- **Toast Alerts**: Sonner notifications on freshness transitions and alignment score threshold crossings

---

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Agent Runtime | Claude Code (Claude Opus 4.6) |
| Backend | Supabase (PostgreSQL + Edge Functions + Realtime) |
| Frontend | React + TypeScript + TanStack Query + Tailwind + shadcn/ui |
| State | Supabase Realtime subscriptions (live updates) |
| Auth | Webhook secret (x-webhook-secret header) |
| Monitoring | pg_cron watchdog for stale progress detection |

---

## Setup

### Prerequisites
- [Claude Code](https://claude.ai/claude-code) CLI installed
- A Supabase project with the ClawBuddy schema deployed
- Node.js 18+ for the frontend

### 1. Configure Environment
```bash
export CLAWBUDDY_API_URL="https://your-project.supabase.co"
export CLAWBUDDY_WEBHOOK_SECRET="your-webhook-secret"
```

### 2. Install Skills
Copy skill files to your Claude Code skills directory:
```bash
mkdir -p .claude/skills/autopilot .claude/skills/done
cp skills/autopilot.md .claude/skills/autopilot/SKILL.md
cp skills/done.md .claude/skills/done/SKILL.md
```

### 3. Install Hooks
Copy hooks and make executable:
```bash
mkdir -p .claude/hooks
cp hooks/*.sh .claude/hooks/
chmod +x .claude/hooks/*.sh
```

Configure hooks in `.claude/settings.local.json`:
```json
{
  "hooks": {
    "SessionStart": [{"command": "bash .claude/hooks/session-start.sh"}],
    "PreCompact": [{"command": "bash .claude/hooks/pre-compact-save.sh"}],
    "PreToolUse": [
      {"matcher": "Bash", "command": "bash .claude/hooks/command-guard.sh \"$TOOL_INPUT\""}
    ]
  }
}
```

### 4. Install Commands
```bash
mkdir -p .claude/commands
cp commands/alignment.md .claude/commands/alignment.md
```

### 5. Deploy Frontend
The Command Center components are React + TypeScript. Wire them into your existing React app or use them as reference for building your own dashboard.

---

## API Contract Reference

### Progress Heartbeat
```json
{
  "request_type": "log",
  "action": "create",
  "category": "observation",
  "message": "Progress: 40% complete. Building edge function handlers.",
  "agent_name": "Sherlock",
  "agent_emoji": "🔍",
  "data": {
    "event_type": "work_progress",
    "run_id": "<uuid>",
    "task_id": "<uuid>",
    "phase": "BUILD",
    "percent_complete": 40,
    "current_action": "Building edge function handlers",
    "blockers": [],
    "eta_minutes": 25
  }
}
```

### Run Lifecycle Events
- `run_start` — Phase 1 of /autopilot
- `work_progress` — Every 5-8 min during active work
- `run_end` — Phase 8, or heal failure (outcome: completed/failed/canceled)
- `stale_progress` — pg_cron watchdog (auto-generated when >10 min silence)

### Alignment Score
```json
{
  "request_type": "insight",
  "action": "create",
  "insight_type": "summary",
  "title": "Alignment Score — 92% (A)",
  "content": "12 checks: 10 passed, 1 warning, 1 failed",
  "data": {
    "event_type": "alignment_score",
    "score": 92,
    "grade": "A",
    "details": [
      {"check": "STATUS.md freshness", "status": "pass", "detail": "Updated 2h ago"}
    ]
  }
}
```

### Build Summary
```json
{
  "request_type": "insight",
  "action": "create",
  "insight_type": "summary",
  "title": "Build Complete: Payment Integration",
  "content": "8/8 phases completed in 47m. 0 heal attempts.",
  "data": {
    "event_type": "build_summary",
    "phases_completed": 8,
    "total_phases": 8,
    "duration": "47m",
    "self_heals": 0,
    "alignment_score": 92
  }
}
```

---

## Self-Evolution

The agent improves its own configuration over time:

| Trigger | Action |
|---------|--------|
| Same error 3+ times | Extracts rule, writes to MEMORY.md |
| User correction | Immediately updates relevant docs |
| Every 5 modifications | Pauses for human review/approval |
| Stale documentation detected | Flags in alignment check, offers to update |

See `docs/self-evolution-rules.md` for the full protocol.

---

## Safety Rails

- `/autopilot` **never deploys** without explicit human approval
- Command guard blocks: `rm -rf /`, force push to main, database resets, `.env` deletion
- Self-healing limited to 5 attempts before escalation
- Self-evolution can add rules but **never remove** existing ones
- Hooks and skills require approval to modify
- All actions logged to dashboard for full audit trail

---

## License

MIT

---

## Credits

Built by [Mani Kanasani](https://github.com/mkanasani) as part of the [ClawBuddy](https://github.com/mkanasani/clawbuddy-kit) AI command center platform.
