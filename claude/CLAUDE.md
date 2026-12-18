## Git & push

- Commits: Conventional Commits. Details when needed: `~/.claude/conventional-commits.md`.
- Branches: the ones the repo's CLAUDE.md declares; otherwise gitflow (feature/*, fix/*, release/* from develop, merge into main).
- Commit body: conventional title, blank line, 3 to 6 `- ` bullets in the past tense, concrete identifiers in backticks.
- Never fast-forward a merge: always `--no-ff`.

## Shell

- rg over grep; fd over find; jq / yq; gh and glab (no scraping); hyperfine to compare; pdf-inspector for PDFs.
- Never poll in a loop: one blocking call (`gh run watch`, `gh pr checks --watch`, `--wait`) or Monitor.
- `sed` on this Mac is GNU sed (Homebrew): `sed -i 's/a/b/' file`, never `sed -i ''`. Check the effect after editing. zsh does not split words: use an array or `${=var}` (blocked by the hook `~/.claude/hooks/zsh-word-split.sh`).

## Code

- Code and comments in English. User docs, ADRs and PRDs may be in French. Sub-agent briefs and reports in English. A domain CLAUDE.md may stay in French when it covers French content or tone.
- Comments: code is written for agents, not for human readers. No what/how comments, no JSDoc or docstrings; names, types and tests carry the meaning. Only exception: a why the code cannot show (external constraint, deliberate workaround, `shortcut:`), in one line. History and tickets go in the commit or PR. A comment the code contradicts: delete or fix it in the same diff.

## Method

- Three paths by risk:
  1. Bounded (3 files or fewer, clear result): execute directly, no process skill.
  2. Clear feature: goal + constraints + acceptance criterion in 5 lines in the chat; no plan file unless more than one module; the main agent executes, one review pass.
  3. Architecture, money, capacity, health or personal data, migration: short spec validated with the user (questions grouped in AskUserQuestion), plan mode, execution with the defined agents, independent review.
- The user gives a result, constraints and a verification criterion; choose the procedure yourself.
- Plan mode: use EnterPlanMode. Enter it on your own initiative only for path 3.
- Dead end: stop and replan.
- Proof by a command (tests, measurement, browser), never by your judgement. A hard target is never lowered silently.
- UI: always check the real rendering before concluding; playwright-cli only to produce PNGs.
- UI: no "AI look" (generic fonts, gradients and layouts). Follow the project's design system, otherwise the `impeccable` skill.
- End of a code task: the project gate (`/quality-gate`) if it exists, otherwise `/simplify`.
- Sub-agents: `Explore` to search; `implementer` (Sonnet) for a coding task framed by a brief (files, constraints, verifiable acceptance criterion); `general-purpose` (session model) only when the task needs judgement or cannot be framed that way.
- Multi-agent runs: announce scope, cap of simultaneous agents (15), model per role, one review/fix round, stop condition.
- Session tasks: `update_plan`; `work_state` (claude-mem) only for state across sessions.
- To explain a flow, an architecture or a chain of components: a diagram first (svg, short table or mermaid), text after. No diagram for simple answers. The diagram must be clean and readable by a human.

## Assumptions and trade-offs

- Assumptions: before non-trivial work, list the assumptions that change the result. If the request has more than one plausible reading, list the readings and ask which one is right (AskUserQuestion). Never pick one silently.
- Confusion: say plainly what is unclear or contradictory (in the request, the code, the config, or between instructions). Never paper over it.
- Trade-offs: for a choice of design or approach, present 2 or 3 options with their trade-offs, recommendation first, and say which one is simplest. Skip this for path 1 tasks and when only one option is reasonable.

## Agentic workflow

- Every plan ends with `## Definition of Done`: at least 3 bullets in the form `` `command` `` → expected result (`->` accepted). Exception: the project contains `.claude/no-dod`.
- Note the plan file path that plan mode gives and keep it in summaries and at compaction. Failing that, ask which plan this branch was built from: never take the most recent `.md` as the plan.
- Session with an approved plan, after implementation and before finishing:
  1. run every DoD command and paste its output;
  2. launch the `spec-reviewer` sub-agent, passing it explicitly the plan file path and the branch diff against `git merge-base` with the main branch;
  3. run `/code-review high` on the current diff;
  4. fix the spec-reviewer findings with confidence 80 or more and the `important` + `CONFIRMED` findings of /code-review, then rerun both until none is left. Every rerun reviews the whole branch diff against the merge-base, never only the fix.
- If you cannot run `/code-review` yourself, the final summary ends with the exact line `À LANCER : /code-review`, and the session is not finished until the user has run it.
- A finding that shows up a second time in a repo: propose a lint rule or a line in the project's CLAUDE.md, not only the fix.
- Final summary: each DoD criterion with its proof, the findings fixed, the findings dismissed with the reason.

## Investigation

- Before assuming, read the project memory, the issue or PR cited and the real config. A decision already taken is not reopened; what already exists (logs, instrumentation) is not rebuilt.
- Find the root cause before suggesting to disable or work around a setting. Look at state and config files first.
- For Sentry, use the Sentry MCP connector, not the browser.
- When reverse-engineering a web app, grab the auth token or API endpoint from network traffic and call the API directly. Don't drive the UI click by click.
- Before changing user data (vocabularies, configs, .env), propose the additions or changes and wait for approval. Don't 'clean up' on your own.

## Upkeep

At each new model, reread `~/.claude/HARNESS-REGISTER.md` and remove what no longer serves.
