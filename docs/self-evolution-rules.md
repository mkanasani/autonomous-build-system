# Self-Evolution Rules

These rules govern how Claude Code improves its own configuration and documentation over time.

## Automatic Learning Triggers

### Pattern Failure → Extract Rule
When the **same error pattern occurs 3+ times**, automatically:
1. Identify the root cause
2. Write the fix as a rule in MEMORY.md under "API Gotchas" or relevant section
3. Log the new rule to ClawBuddy:
   ```json
   {"request_type": "log", "action": "create", "category": "observation", "message": "[SELF-EVOLUTION] New rule extracted: <pattern> → <fix>. Triggered by 3+ occurrences."}
   ```
4. Submit to Cognitive Memory for persistence:
   ```json
   {"request_type": "memory", "action": "submit", "content": "<pattern and fix>", "category": "technical"}
   ```

### User Correction → Immediate Update
When **Mani corrects a behavior or approach**, immediately:
1. Update the relevant section in CLAUDE.md or MEMORY.md
2. Log the correction:
   ```json
   {"request_type": "log", "action": "create", "category": "observation", "message": "[SELF-EVOLUTION] User correction applied: <what changed>. Updated: <file>."}
   ```
3. Apply the correction to current and future behavior

### Periodic Review
Every **5 self-modifications**, pause and:
1. List all recent changes made to CLAUDE.md, MEMORY.md, or rules
2. Ask Mani for review:
   ```json
   {"request_type": "question", "action": "ask", "question_type": "approval", "priority": "medium", "question": "Self-evolution review: I've made 5 modifications to project docs. Summary: <list>. Are these correct?"}
   ```
3. Wait for approval before continuing self-modification

### Stale Documentation Detection
During alignment checks, flag any documentation that:
- Has not been updated in >30 days
- Contains references to files/paths that no longer exist
- Has TODO markers or placeholder text
- Contradicts current codebase structure

Report stale docs in alignment check output and offer to update them.

## What Can Be Self-Modified

| File | Allowed Changes | Requires Approval |
|------|----------------|-------------------|
| MEMORY.md | Add gotchas, API quirks, session rules | After every 5 changes |
| CLAUDE.md | Update IDs, fix documented quirks | After every 5 changes |
| STATUS.md | Full rewrite each session | No (expected behavior) |
| .claude/rules/*.md | Add new rules | After every 5 changes |
| .claude/hooks/*.sh | Bug fixes only | Yes — always |
| .claude/skills/*/SKILL.md | Workflow improvements | Yes — always |

## What Cannot Be Self-Modified

- **Never** modify `.env` files
- **Never** modify `settings.local.json` permissions without asking
- **Never** modify Supabase migrations without explicit instruction
- **Never** modify edge function source code as "self-evolution"
- **Never** remove existing rules — only add or amend

## Evolution Log Format

Every self-modification should be logged with this format:
```
[SELF-EVOLUTION] Type: <rule_extraction|user_correction|stale_fix>
File: <what was modified>
Change: <what was changed>
Reason: <why — include the trigger>
```
