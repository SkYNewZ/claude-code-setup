# bootstrap

[Version française](README.fr.md)

A Claude Code skill that prepares a repository for work with a coding agent, or audits one that is already prepared.
It writes no feature code. It installs the checks every later change has to pass, which is why I call it a meta skill.

![How /bootstrap works](docs/flow.svg)

## What it does

Run `/bootstrap` in a Go, TypeScript, Rust or Python (uv) repository. The skill reads the project, reads your global Claude Code
setup in `~/.claude`, asks a few questions, then writes these files:

| File | What it gives you |
|---|---|
| `Makefile` | `make verify`, the one command that runs format check, lint, types, tests, mutation testing and build |
| `scripts/mutate.sh` | Mutation testing on what changed since the base branch, with a score that fails under 80 % |
| `.claude/hooks/format.sh` | Formats each file the agent edits. It never blocks and stays silent |
| `.claude/settings.json` | Wires the hooks. No permission and no deny rule is added |
| `CLAUDE.md` | The commands above, then a short architecture section. Under 60 lines |
| `.github/workflows/verify.yml` | Runs `make verify` on pull requests and the full mutation run on the main branch |
| `.gitignore` | The official template for the stack from [github/gitignore](https://github.com/github/gitignore) |

Three more are optional: a Stop hook that runs `make check` when a turn ends, a read-only reviewer agent for the
areas you name as sensitive, and path-scoped rules for facts the code does not show.

## Why mutation testing

A test suite can pass while checking nothing. Mutation testing changes the code on purpose (`>=` becomes `>`, a
function returns `true`) and reruns the tests. A change no test notices is a surviving mutant. `make mutate` prints
each one as `survivor file:line` and fails when fewer than 80 % are caught, so an agent cannot call a task done with
tests that assert nothing.

The tools are gremlins for Go, StrykerJS for TypeScript, cargo-mutants for Rust and mutmut for Python.

## It reads your global setup first

Before writing anything, `bootstrap.sh inventory` lists what `~/.claude` already provides: rules, agents, hooks,
allowed commands. None of that is copied into the project. A reviewer agent whose name would hide a global agent is
refused, and a project that already formats files with its own hook keeps it as the only one.

## Commands

| Command | Effect |
|---|---|
| `/bootstrap` | The whole procedure. On an equipped project it starts with the audit |
| `/bootstrap audit [dir]` | Lists gaps and changes nothing |
| `/bootstrap detect [dir]` | Prints what the project is made of, as JSON |
| `/bootstrap inventory` | Prints what the global setup provides, as JSON |
| `/bootstrap apply [dir] --answers file.json` | Writes the files from an answers file, without the interview |
| `/bootstrap selftest [dir]` | Sends each hook a fake payload and checks its effect |

The directory defaults to the current one. Each subcommand is also a plain script call:
`scripts/bootstrap.sh audit`.

## The audit

`audit` prints one line per gap, in three kinds:

- `OBSOLETE`: something current Claude Code no longer accepts, such as a hook matcher naming the removed `MultiEdit` tool.
- `DUPLICATE`: something the global setup already does, such as a permission allowed twice or an instruction copied
  from the global `CLAUDE.md`.
- `MISSING`: a piece of the harness that is absent, such as mutation testing without a failing threshold.

It exits 1 when a gap remains, so it can run in CI.

## What it will not do

It never commits and never pushes. A file that exists and differs is shown as a diff and left alone until you accept
it. `Makefile`, `.gitignore` and `CLAUDE.md` receive a marked block appended at the end, and your own lines stay where
they are. Running it twice changes nothing the second time.

## Install

```bash
cp -R templates/skills/bootstrap ~/.claude/skills/bootstrap
```

Then type `/bootstrap` in any Claude Code session. You need `jq`, `git` and `gh`, plus the tools of your stack;
`detect` names the missing ones with their install command.

## Limits

- One stack per project, detected at the repository root.
- TypeScript projects must test with Vitest, and StrykerJS 10 needs TypeScript 6: it cannot read a tsconfig under TypeScript 7.
- gremlins skips files git does not track yet. When a new Go file is untracked, the run covers the whole module.
- Python projects must use uv (`pyproject.toml` and `uv.lock`), ruff, ty and pytest. mutmut mutates whole changed files, not changed lines.
- The generated workflow passes `actionlint`. It has not run on GitHub yet.
- The interview needs an interactive session. Headless runs go through `--answers`.

## Tests

```bash
tests/run.sh               # everything, about 20 minutes
tests/run.sh --only hooks  # one case
```

The suite builds throwaway Go, TypeScript, Rust and Python projects, lays the harness down, plants a weak test and checks that
`make mutate` fails on it. The `skill` and `args` cases call `claude -p` and use your account.
