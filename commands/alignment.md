# /alignment — ClawBuddy Alignment Check

Run the alignment scoring system to evaluate project health.

## What to do when this command is invoked:

1. Run the alignment check script:
```bash
bash .claude/hooks/alignment-check.sh
```

2. Review the output — it runs 12 checks:
   - STATUS.md freshness (<24h)
   - MEMORY.md content depth
   - All "doing" tasks have assignees
   - No tasks stuck >48h in "doing"
   - Sherlock status is online
   - No stale high-priority questions
   - Recent AI Log entries exist
   - Git working tree is clean
   - CLAUDE.md exists and is substantial
   - Hooks are configured
   - Skills Factory is healthy
   - Edge functions directory exists

3. The script automatically:
   - Pushes the score as a ClawBuddy insight card
   - Sets the status ring color based on score (green ≥90%, yellow ≥60%, red <60%)

4. If score is below 80%, identify the failing checks and offer to fix them:
   - Stale STATUS.md → Update it
   - Unassigned tasks → Assign them
   - Stuck tasks → Move to needs_input or done
   - No recent logs → Create a session log
   - Uncommitted changes → Offer to commit

5. Log the alignment result:
```
{"request_type": "log", "action": "create", "category": "observation", "message": "Alignment check: X% (grade). N passed, N warnings, N failed."}
```
