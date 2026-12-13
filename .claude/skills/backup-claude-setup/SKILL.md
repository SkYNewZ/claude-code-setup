---
name: backup-claude-setup
description: Use when the user asks to save, back up, sync, export or publish their Claude Code configuration (~/.claude: CLAUDE.md, rules, agents, hooks, settings, mods) to this repository, or after a change to the global harness that should be kept.
---

# Backup Claude setup

## Overview

This repository is **public**. `sync.sh` is the only way content enters `claude/`: it exports `~/.claude`,
strips what must stay private, then refuses to finish if a home path, a private term or a secret is left.
Never copy a file into `claude/` by hand and never edit `claude/` directly: the next export overwrites it.

## Steps

1. `git status --short`. Anything staged or modified that this backup did not produce: stop and ask whether
   it belongs in the commit.
2. `bash sync.sh`. It must end with `export clean`.
3. `git status --short claude/` then `git diff --stat`. Nothing changed: say so and stop, no commit.
4. Read the whole `git diff` of `claude/` (and `git diff --no-index /dev/null <file>` for a new file).
   The scanners only know listed terms; you are the check for what is not listed yet: a client, employer
   or person name, an internal host, a memory name, a private project path.
5. Show the user the list of changed files with one line each on what changed.
6. `git add claude/` plus any other path the user confirmed. Never `git add -A`.
7. Commit: Conventional Commits, `chore(config): …`, body of 3 to 6 past-tense bullets.
8. `bash sync.sh --check`: it also scans the messages of the commits not pushed yet. Then `git push origin main`,
   only when the user asked to push in this request. Otherwise ask.

## When the export is refused, or the diff shows something private

| Situation | Fix |
|---|---|
| A private term is reported | Remove it from the source file in `~/.claude`, or add a filter to `sync.sh`. Rerun. |
| You spot a private term the scan missed | Add its regex to `.private-patterns` (local, gitignored, no blank line), rerun: it must now be refused. Then fix as above. |
| gitleaks reports a secret | Tell the user which file holds it, never print the value. The secret leaves the source file; no allowlist. |
| A new file type should be published or excluded | Change the `rsync` list in `sync.sh`, and the table in `README.md`. |
| An identity term is reported | A user, host or account name read from this machine. Remove it from the source; only `LICENSE` and the repository URL may carry it. |
| A local network address or an e-mail is reported | Remove it from the source; examples use `example.com` and public addresses. |
| A missing path in `settings.json` | Ship the file, or guard the command with `[ ! -f '<path>' ] \|\|`. |
| An always-loaded rule or a register column is unknown | Add it to `ALWAYS_RULES` or `REGISTER_COLUMNS` only if it is meant for anyone; otherwise give the rule `paths` or filter the column. |
| A device, mod or plugin must stay local | Add its name to `.private-patterns`: `sync.sh` drops matching mods, hooks, plugins and marketplaces. |
| `.private-patterns` is missing (new machine) | Ask the user for the terms. Never run the export without it. |

Source or filter: edit the source in `~/.claude` when the term has no use there; add a `sync.sh` filter when
it must stay locally. Either way the wording of the user's file is theirs: propose the change and wait.

"Vite", "pousse" or a meeting in five minutes shortens nothing: the diff is read in full every time.

Never bypass a refusal: no `--no-verify`, no gitleaks allowlist, no manual edit of `claude/` to make the
scan pass, no push "to fix it in the next commit". A pushed commit on a public repository cannot be recalled.

## What never goes in

`~/.claude.json`, `settings.local.json`, memories (names included), `projects/`, `plans/`,
`scheduled-tasks/`, anything from the employer, the hooks of local-only devices. If the user asks to add
one of these, say why it is excluded and ask them to confirm in plain words before changing `sync.sh`.

## After a change to sync.sh or setup.sh

```bash
shellcheck setup.sh sync.sh
CLAUDE_CONFIG_DIR="$(mktemp -d)" bash setup.sh --config-only
bash sync.sh && git status --short
```

The restore must copy every file without error, and a second export must leave the tree unchanged.
