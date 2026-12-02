---
name: bootstrap
description: Equip a project for agentic development with Claude Code, or audit one that is already equipped - project CLAUDE.md, .claude/settings.json hooks, a single `make verify` gate, mutation testing with a failing threshold, CI. Use on /bootstrap, "bootstrap this project", "set up the harness here", "audit the Claude setup of this repo".
argument-hint: "[detect|inventory|apply|audit|selftest] [dir] [--answers file.json]"
allowed-tools: Bash(*/skills/bootstrap/scripts/bootstrap.sh *), Bash(make verify*), Bash(claude doctor*), Bash(claude --version*)
disable-model-invocation: true
---

# Bootstrap

`${CLAUDE_SKILL_DIR}/scripts/bootstrap.sh` (below: `bootstrap.sh`) does every mechanical step: detection, reading the
global setup, generating files, diffing, auditing, testing hooks. You interview, decide, and relay. Never hand-write
a file the script generates, and never commit or push.

Supported stacks: Go, TypeScript, Rust, Python (uv), one per project. For anything else, say so and stop.

## Arguments: `$ARGUMENTS`

- Starts with `detect`, `inventory`, `apply`, `audit` or `selftest`: run `bootstrap.sh $ARGUMENTS`, print its output unchanged, stop.
- Contains `--answers <file>`: skip step 4 only, and ask nothing. Every other step still runs, `init` included.
  Accept only additive changes (`Makefile`, `.gitignore`, `CLAUDE.md`, `.claude/settings.json`: a managed block or a
  merge); leave any other differing file pending and report it.
- Empty, or a directory: run the whole procedure there (default `.`).

## Procedure

1. **Check the ground.** Run `claude --version`, then read `references/assumptions.md` and check each assertion
   against the doc page it names (one fetch per page, asking for those facts by name: the pages are long). A fact
   you could not find is "not confirmed", not "changed". A changed fact: tell the user, the installed CLI wins, and
   adapt. Docs unreachable: say so (a network filter may be holding the request) and go on; step 6 proves the hooks
   by running them.
2. **Inventory.** `bootstrap.sh inventory` lists what the global setup already provides. Nothing it lists is ever
   written into the project: refer to it by name instead.
3. **Detect.** `bootstrap.sh detect [dir]`. If `equipped` is true, do step 7 first and show its findings before
   writing anything; the final report then opens with those first `OBSOLETE`, `DUPLICATE` and `MISSING` lines,
   copied as printed, and says which ones are now closed.
4. **Interview** with AskUserQuestion, in short rounds, detected values first as the recommended option:
   stack and formatter if ambiguous; mutation threshold (80) and base branch; CI (`github` or `none`); the Stop hook
   (off by default: it runs `make check` once per state of the tree, not the full gate); sensitive areas, which become
   a read-only reviewer agent; facts specific to this project that the code does not show, which become path-scoped
   rules; each tool in `missing`, with its install command, installed only on a yes.
   Write the result to a temporary JSON file:

   ```json
   {
     "stack": "go | typescript | rust | python",
     "formatter": "biome | prettier",
     "threshold": 80,
     "base": "main",
     "ci": "github | none",
     "stop_hook": false,
     "reviewer": { "name": "billing", "paths": ["internal/billing/**"], "focus": "money" },
     "rules": [{ "name": "billing", "paths": ["internal/billing/**"], "body": "Amounts are integer cents." }]
   }
   ```

   Every key is optional; `reviewer` and `rules` only when the user named something.
5. **Apply.** `bootstrap.sh apply [dir] --answers <file>`. Lines read `+ created`, `~ replaced`, `? pending`.
   Exit 3 means pending files: show each diff, ask per file, rerun with one `--accept <path>` per yes. Use `--yes`
   only if the user asked to replace everything.
   Then `CLAUDE.md`: if it holds nothing but the managed block, invoke the `init` skill to add the architecture and
   the invariants (if it is unavailable, write an Architecture section of at most 15 lines from the code). Prune:
   remove what the global `CLAUDE.md` and rules already say, what reading the code shows, and generic advice. Keep
   the managed block intact and the file under 60 lines.
6. **Prove.** `bootstrap.sh selftest [dir]`, `make verify`, `claude doctor` (an `Invalid settings` section is a
   failure). Fix what fails. Report: files written, what was left out because the global setup has it (by name),
   pending files, missing tools.
7. **Audit.** `bootstrap.sh audit [dir]` prints `OBSOLETE`, `DUPLICATE` (with the global setup) and `MISSING` lines:
   relay them as they are, grouped. When `CLAUDE.md` exists and the `claude-md-management:claude-md-improver` skill is
   available, add its report. Change something only on the user's yes; with `--answers`, fill the `MISSING` lines only.

## Final report

After a full procedure (with or without `--answers`), answer with these five sections, in this order:

1. **Gaps before writing**: the lines of the first audit, copied as printed (`OBSOLETE …`, `DUPLICATE …`,
   `MISSING …`), each marked closed or still open. On a project that was not equipped: "none, new project".
2. **Written**: files created, files changed, files left pending.
3. **Left out**: what was not generated because the global setup provides it, by name.
4. **Proof**: the result of `selftest`, `make verify`, `claude doctor` and the last `audit`.
5. **Not done**: every step of the procedure you skipped or could not finish (doc check, `init`, a missing tool),
   with the reason. Skipping a step is a failure to report here, never a silent shortcut.

## What to generate, and what not to

- Mechanisms, not prose: a hook, a `make` target or a test beats an instruction.
- No new `deny` or `ask` rule, no style rule, no permission the global `allow` list already grants.
- A rule only for a fact specific to this project, always with `paths`.
- When a tool's flag is in doubt, read its current documentation before changing a profile.
