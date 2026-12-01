# Harness register

Index: [Rules](#rules) · [Locks](#locks) · [Hooks](#hooks) · [Disabled tools](#disabled-tools) · [Dropped](#dropped) · [Lock limits](#lock-limits)

Not loaded automatically. One row per item. Review column: `next model` = reread when the model changes.
Evidence counts come from the transcript scan of 2026-11-30 (2,812 user messages, 2026-06-22 → 2026-11-30, approximate).

## Rules

File: `~/.claude/CLAUDE.md` unless noted.

| Item | Why (incident or evidence) | Added | Review |
|---|---|---|---|
| Before assuming, read memory/issue/config | 15 corrections; 2026-10-27 price already decided in an issue; 2026-10-25 env vars looked up in Dokploy, live in Doppler | 2026-12-01 | next model |
| UI: no "AI look" | 11 corrections; 2026-10-20 "Pas de IA slope, pas de fonts type IA" | 2026-12-01 | next model |
| UI: check the real rendering | 11 corrections "still broken after done"; 2026-10-09 white screen on iPadOS | before 2026-11 | next model |
| Proof by a command | same 11 corrections | before 2026-11 | next model |
| Branches, `--no-ff`, commit body | 13 Git corrections (2026-09-16 "Non contre develop !") | before 2026-11 | next model |
| rg/fd/jq/gh/glab, hyperfine, pdf-inspector | 57,596 rg, 2,315 fd, 12 hyperfine, 39 pdf-inspector calls; still 17,052 grep | before 2026-11 | next model |
| No polling loop; `sed -i`, zsh | 113 `gh run watch`; 1,542 `sed -i`; past incident | before 2026-11 | next model |
| Comments short, code in English | 2026-09-04 "Phrase/commentaire court, pas de prose" | before 2026-11 | next model |
| Three paths, `/quality-gate` else `/simplify` | 344 `/simplify`, 141 `/quality-gate` calls | 2026-10-27 | next model |
| Sub-agent routing, cap of 15 | 2026-10-20/21: ~45 % of weekly quota burnt in 8 h | before 2026-11 | next model |
| Diagram first, `update_plan`, `work_state` | 176 visualize, 846 `work_state_write` calls | before 2026-11 | next model |
| Sentry via MCP; Context7 (`rules/context7.md`) | 190 and 540 calls | before 2026-11 | next model |
| Agentic workflow (DoD, spec-reviewer, /code-review) | added by the user, too recent to judge | 2026-12-01 | next model |
| Root cause first; API over UI clicks | no evidence searched yet | before 2026-11 | 2027-01 |
| Little Snitch (`rules/little-snitch.md`, detail in `docs/little-snitch-diagnostic.md`) | 2026-11-03 correction; past incident | before 2026-11 | next model |

## Locks

File: `~/.claude/settings.json` → `permissions.ask` (109 rules). The user's click is required, even in auto mode.

| Lock | Why | Added | Review |
|---|---|---|---|
| Merge (`gh pr merge`, `glab mr merge`, API merge, MCP merge, auto-merge) | "ne merge pas, je merge moi-même" in 19 sessions; 2026-09-16 "NON NE MERGE PAS DIRECTEMENT" | 2026-12-01 | next model |
| Destructive git (`reset --hard`, `clean`, forced push) | past incident (4 doc files lost) | 2026-12-01 | next model |
| Release (`git push` of `vX.Y.Z` / `--tags`, `gh release create`) | a `vX.Y.Z` tag deploys production at once; past incident | 2026-12-01 | next model |
| Destructive infra (`kubectl delete`, `helm uninstall`, `terraform/tofu apply`, docker volume/system prune) | broad allows `docker *`, `kubectl *`, `helm *`, `terraform *` | 2026-12-01 | next model |
| Mail send (Gmail `send_message`, Resend `send-*`) | outward-facing, cannot be undone | 2026-12-01 | next model |
| Stripe write (`stripe_api_write`) | money | 2026-12-01 | next model |
| Dokploy write (deploy, update, delete, save, stop…) | production deploys | 2026-12-01 | next model |

## Hooks

| Item | Why | Added | Review |
|---|---|---|---|
| `hooks/no-skipci-on-tip.sh` (PreToolUse, exit 2) | 2026-10-29: a `[skip ci]` tip commit was pushed and skipped the PR gate | 2026-10-29 | next model |

## Disabled tools

| Item | Why | Added | Review |
|---|---|---|---|
| Plugin `marketing-skills` off globally, on in one project | ~58 calls in 5 months, all product-marketing work | 2026-12-01 | next model |
| Plugin `cloudflare` off | 5 calls; MCP never authenticated | 2026-12-01 | next model |
| `disableClaudeAiConnectors: true` | terminal only; the desktop app keeps its connector picker | 2026-12-01 | next model |

## Dropped

| Item | Why | Date |
|---|---|---|
| LSP line (3 instructions) | 12 LSP calls vs 57,596 rg: not followed | 2026-12-01 |
| "push to main" and "`[skip ci]` on tip" lines | user request; the hook still enforces `[skip ci]` | 2026-12-01 |
| `@conventional-commits.md` import | replaced by a pointer: imports load eagerly | 2026-12-01 |
| Corrections not turned into rules: act without asking (6), others' environment (4 + 31), Chrome when logged in (7), short texts (11), over-doing (12), sub-agents (7), French (3), package.json bump (7, in `release.md`), graphify (8, tool gone) | user choice | 2026-12-01 |

## Lock limits

- Mail or payment sent by application code, `curl` or the `stripe` CLI is not stopped.
- A rule matches the command as written: an unusual form can slip past a pattern.
- `--force-with-lease` prompts too. Local `git merge` is not locked.
- Behaviour of `ask` rules in sub-agents and unattended runs is not documented.

