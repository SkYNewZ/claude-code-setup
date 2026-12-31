# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Public backup of a personal Claude Code configuration (`~/.claude`), with the script that restores it on a
bare Mac and the one that keeps a Linux machine in step. `README.md` is the user documentation, in French; code and this file are in English.

## Commands

```bash
./sync.sh                                                # export ~/.claude → claude/, sanitized, then scan
./sync.sh --check                                        # every check, unpushed commit messages included; claude/ untouched
./setup.sh                                               # full restore: tools, config, gitignore, plugins
CLAUDE_CONFIG_DIR="$(mktemp -d)" ./setup.sh --config-only   # restore test: claude/ only, nothing outside that directory
shellcheck setup.sh sync.sh pull.sh pull-skills.sh       # must print nothing
gitleaks detect --source . --no-banner                   # history scan
```

After any change to a script: shellcheck, the restore test, then `./sync.sh && git status --short`
(a second export must leave the tree unchanged). The restore test skips `install_shared`: run `setup.sh --config-only`
or `pull.sh` with a temporary `HOME` holding empty `.codex` and `.gemini` directories to cover it.

## Architecture

Three scripts work around `claude/`, a fourth handles the skills:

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
  replacing files that differ, unless `--force`, and keeps a `.bak-<timestamp>`), renders the placeholders, then adds marketplaces and plugins.
  `install_shared` moves the instructions to `~/.agents/AGENTS.md`, links every agent to it, and generates the
  Codex and Antigravity reviewers from `agents/reviewer.md`: that file is the only one to edit.
- `pull.sh` (repo → Linux machine) runs daily from `systemd/`: fast-forward only, never pushes, sets aside the files
  dropped from `claude/`, then runs `setup.sh --config-only --force`. The last applied commit is written at the end,
  so an interrupted run starts again. A push to `main` therefore changes that machine without anyone looking.
- `pull-skills.sh` (skills backup → Linux machine) runs after `pull.sh` in the same service: pulls the Skills Manager
  library, deploys `PRESETS` to `AGENTS`, and undeploys what left those presets since the last run. Skills deployed by hand stay.
  `EXTERNAL` skills, too big for that backup, are installed, updated and deployed from their own repository.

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
