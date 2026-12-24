# Harness register

Index: [Rules](#rules) · [Locks](#locks) · [Hooks](#hooks) · [Disabled tools](#disabled-tools) · [Dropped](#dropped) · [Lock limits](#lock-limits)

Not loaded automatically. One row per item. Review column: `next model` = reread when the model changes.

## Rules

File: `~/.agents/AGENTS.md` unless noted; `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`, `~/.gemini/config/AGENTS.md` and `~/.config/opencode/AGENTS.md` link to it (2026-12-24). The PC follows the `claude-code-setup` repository once a day (`pull.sh`): a change reaches it after an export and a push.
Proof: `helps` (a check showed the rule changes the outcome), `no effect`, or `untested`. Usage counts are not proof. At its review date an `untested` rule gets one check (same task with and without the line, on the current model); `no effect` moves it to Dropped.

| Item | Added | Review | Proof |
|---|---|---|---|
| UI: no "AI look" | 2026-12-01 | next model | untested |
| UI: check the real rendering | before 2026-11 | next model | untested |
| Proof by a command | before 2026-11 | next model | untested |
| Branches, `--no-ff`, commit body | before 2026-11 | next model | untested |
| `pdf-inspector`, GNU `sed` | before 2026-11 | next model | untested |
| Comments short, code in English | before 2026-11 | next model | untested |
| Short spec for money, health, migration, architecture; `/quality-gate` or `/simplify` plus one review before a merge | 2026-10-27 | next model | untested |
| Model routing (`## Model routing`; replaces `implementer` as the default for coding tasks) | 2026-12-22 | 2027-01, then next model | untested |
| Diagram first | before 2026-11 | next model | untested |
| Global MCP servers in T3 Code only (`context7`, `dokploy`, `sentry`; PC: `context7`) | 2026-12-24 | next model | untested |
| One check named before the work; one `reviewer` agent (Claude, Codex, Antigravity) | 2026-12-24 | next model | untested |
| claude-mem: 10 notes at start, `code--chill`, no sub-agent notes, no work state | 2026-12-24 | 2026-12-31 | untested |

## Locks

File: `~/.claude/settings.json` → `permissions.ask` (126 rules). The user's click is required, even in auto mode.

| Lock | Added | Review |
|---|---|---|
| Merge (`gh pr merge`, `glab mr merge`, API merge, MCP merge, auto-merge) | 2026-12-01 | next model |
| Destructive git (`reset --hard`, `clean`, forced push) | 2026-12-01 | next model |
| Release (`git push` of `vX.Y.Z` / `--tags`, `gh release create`) | 2026-12-01 | next model |
| Destructive infra (`kubectl delete`, `helm uninstall`, `terraform/tofu apply`, docker volume/system prune) | 2026-12-01 | next model |
| Mail send (Gmail `send_message`, Resend `send-*`) | 2026-12-01 | next model |
| Stripe write (`stripe_api_write`) | 2026-12-01 | next model |
| Dokploy write (deploy, update, delete, save, stop…) on the `dokploy` server of T3 Code; its 20 read tools are allowed | 2026-12-01 | next model |
| Destructive local (`find -delete`, `git checkout -f`, `stash drop/clear`, `branch -D`, `dropdb`) | 2026-12-06 | next model |

## Hooks

| Item | Added | Review |
|---|---|---|
| `hooks/no-skipci-on-tip.sh` (PreToolUse, exit 2) | 2026-10-29 | next model |

## Disabled tools

| Item | Added | Review |
|---|---|---|
| Plugin `marketing-skills` off globally, on in one project | 2026-12-01 | next model |
| Plugin `cloudflare` off | 2026-12-01 | next model |
| Plugin `superpowers` off | 2026-12-06 | next model |
| `disableClaudeAiConnectors: true` | 2026-12-01 | next model |

## Dropped

| Item | Date |
|---|---|
| LSP line (3 instructions) | 2026-12-01 |
| "push to main" and "`[skip ci]` on tip" lines | 2026-12-01 |
| `@conventional-commits.md` import | 2026-12-01 |
| Method, assumptions, investigation, shell habits, always-on ADHD ruleset; rules `context7`, `postgresql`, `little-snitch`, `3d-models` (now a skill) | 2026-12-24 |
| Corrections not turned into rules: act without asking (6), others' environment (4 + 31), Chrome when logged in (7), short texts (11), over-doing (12), sub-agents (7), French (3), package.json bump (7, in `release.md`), graphify (8, tool gone) | 2026-12-01 |
| Multi-agent line (cap of 15 agents, one round) and the agent `implementer` | 2026-12-24 |

## Lock limits

- Mail or payment sent by application code, `curl` or the `stripe` CLI is not stopped.
- A rule matches the command as written: an unusual form can slip past a pattern.
- `--force-with-lease` prompts too. Local `git merge` is not locked.
- Headless (`claude -p`, 2.1.335, tested 2026-12-06 with `git clean -n`): an `ask` rule denies the call; an unlocked command still runs. Not tested: bypass-permissions mode and the scheduled-task runner.
- Sub-agents (tested 2026-12-06, same command): the `ask` rule applies and the sub-agent waits for the user's click.

