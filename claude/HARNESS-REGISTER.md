# Harness register

Index: [Rules](#rules) · [Locks](#locks) · [Hooks](#hooks) · [Disabled tools](#disabled-tools) · [Dropped](#dropped) · [Lock limits](#lock-limits)

Not loaded automatically. One row per item. Review column: `next model` = reread when the model changes.

## Rules

File: `~/.claude/CLAUDE.md` unless noted.
Proof: `helps` (a check showed the rule changes the outcome), `no effect`, or `untested`. Usage counts are not proof. At its review date an `untested` rule gets one check (same task with and without the line, on the current model); `no effect` moves it to Dropped.

| Item | Added | Review | Proof |
|---|---|---|---|
| Before assuming, read memory/issue/config | 2026-12-01 | next model | untested |
| UI: no "AI look" | 2026-12-01 | next model | untested |
| UI: check the real rendering | before 2026-11 | next model | untested |
| Proof by a command | before 2026-11 | next model | untested |
| Branches, `--no-ff`, commit body | before 2026-11 | next model | untested |
| rg/fd/jq/gh/glab, hyperfine, pdf-inspector | before 2026-11 | next model | untested |
| No polling loop; `sed -i`, zsh | before 2026-11 | next model | untested |
| Comments short, code in English | before 2026-11 | next model | untested |
| Three paths, `/quality-gate` else `/simplify` | 2026-10-27 | next model | untested |
| Sub-agent routing, cap of 15 | before 2026-11 | next model | untested |
| Diagram first, `update_plan`, `work_state` | before 2026-11 | next model | untested |
| Sentry via MCP; Context7 (`rules/context7.md`) | before 2026-11 | next model | untested |
| Agentic workflow (DoD, spec-reviewer, /code-review) | 2026-12-01 | next model | untested |
| Root cause first; API over UI clicks | before 2026-11 | 2027-01 | untested |

## Locks

File: `~/.claude/settings.json` → `permissions.ask` (121 rules). The user's click is required, even in auto mode.

| Lock | Added | Review |
|---|---|---|
| Merge (`gh pr merge`, `glab mr merge`, API merge, MCP merge, auto-merge) | 2026-12-01 | next model |
| Destructive git (`reset --hard`, `clean`, forced push) | 2026-12-01 | next model |
| Release (`git push` of `vX.Y.Z` / `--tags`, `gh release create`) | 2026-12-01 | next model |
| Destructive infra (`kubectl delete`, `helm uninstall`, `terraform/tofu apply`, docker volume/system prune) | 2026-12-01 | next model |
| Mail send (Gmail `send_message`, Resend `send-*`) | 2026-12-01 | next model |
| Stripe write (`stripe_api_write`) | 2026-12-01 | next model |
| Dokploy write (deploy, update, delete, save, stop…) | 2026-12-01 | next model |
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
| Corrections not turned into rules: act without asking (6), others' environment (4 + 31), Chrome when logged in (7), short texts (11), over-doing (12), sub-agents (7), French (3), package.json bump (7, in `release.md`), graphify (8, tool gone) | 2026-12-01 |

## Lock limits

- Mail or payment sent by application code, `curl` or the `stripe` CLI is not stopped.
- A rule matches the command as written: an unusual form can slip past a pattern.
- `--force-with-lease` prompts too. Local `git merge` is not locked.
- Headless (`claude -p`, 2.1.335, tested 2026-12-06 with `git clean -n`): an `ask` rule denies the call; an unlocked command still runs. Not tested: bypass-permissions mode and the scheduled-task runner.
- Sub-agents (tested 2026-12-06, same command): the `ask` rule applies and the sub-agent waits for the user's click.

