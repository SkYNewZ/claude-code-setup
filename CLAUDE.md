# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Public backup of a personal Claude Code configuration (`~/.claude`), with the script that restores it on a
bare Mac. macOS + Homebrew only. `README.md` is the user documentation, in French; code and this file are in English.

## Commands

```bash
./sync.sh                                                # export ~/.claude → claude/, sanitized, then scan
./sync.sh --check                                        # every check, unpushed commit messages included; claude/ untouched
./setup.sh                                               # full restore: tools, config, gitignore, plugins, MCP
CLAUDE_CONFIG_DIR="$(mktemp -d)" ./setup.sh --config-only   # restore test: copies claude/ only, touches nothing else
shellcheck setup.sh sync.sh                              # must print nothing
gitleaks detect --source . --no-banner                   # history scan
```

After any change to `sync.sh` or `setup.sh`: shellcheck, the restore test, then `./sync.sh && git status --short`
(a second export must leave the tree unchanged).

## Architecture

Two scripts mirror each other around `claude/`:

- `sync.sh` (source Mac → repo) copies a fixed list from `~/.claude` into a temporary directory, then sanitizes:
  `settings.json` becomes a template (`__CLAUDE_DIR__`, `__HOME__`, `__BREW_PREFIX__`), `plugins.json` is generated
  from the plugin state files. Mods, hooks, plugins and marketplaces whose name matches `.private-patterns` are
  dropped. The register keeps only the sections of `PUBLIC_SECTIONS` and the columns of `REGISTER_COLUMNS` (the
  `Why` column is cut); an unknown section or column stops the export, and so does an always-loaded rule outside
  `ALWAYS_RULES` or a settings path that is neither shipped nor guarded. The scans cover the export, every other
  published file and the unpushed commit messages: absolute home path, `.private-patterns` term, memory name,
  identity term read at run time (git user, `$USER`, host, `id -F`, remote owner; only `LICENSE` and the repo URL
  may carry it), local network address or host, e-mail, gitleaks. `claude/` is replaced only when clean;
  `--check` runs everything and replaces nothing.
- `setup.sh` (repo → new Mac) installs `Brewfile` and three npm tools, copies `claude/` into the config dir (it asks before
  replacing files that differ, unless `--force`, and keeps a `.bak-<timestamp>`), renders the placeholders, then adds marketplaces, plugins and the Context7 MCP.

`claude/` is generated: never edit it by hand, change the source in `~/.claude` or the filters in `sync.sh`.
`claude/CLAUDE.md` is the exported global instruction file, not this repository's instructions.

## Invariants

- This repository is public. Nothing enters `claude/` except through `sync.sh`; a refused export is fixed at the
  source or in the filters, never bypassed.
- `.private-patterns` is local and gitignored (one regex per line, no blank line). Published files, scripts
  included, must not contain any term it lists: scripts read the file instead of naming terms.
- Never published: `~/.claude.json`, `settings.local.json`, memories (names included), sessions, plans,
  scheduled tasks, anything employer-related.
- `templates/skills/writing-adrs/` stays at this exact path: a skill manager installs that skill from it.
- Trunk only: commit directly on `main`, Conventional Commits. No branch, no PR. Force-push only on the
  user's explicit request.
- Scripts never write to `~/.claude` during development: test `sync.sh` against a temporary copy
  (`CLAUDE_CONFIG_DIR=<copy> ./sync.sh`) and `setup.sh` into a temporary directory.
- A new published or excluded path means three edits together: the `rsync` list in `sync.sh`, the tables in
  `README.md`, and the restore test.

## Backup procedure

Use the project skill `/backup-claude-setup` (`.claude/skills/backup-claude-setup/SKILL.md`).
