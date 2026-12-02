# Assumptions the generated files rely on

Checked on 2026-12-01 against Claude Code 2.1.333. Each line is one fact to confirm on the page it names
(base URL `https://code.claude.com/docs/en/`, append `.md`). If a fact no longer holds, the installed CLI wins:
tell the user, then fix the template or the audit check that depends on it.

## Claude Code

| # | Page | Fact | Used by |
|---|---|---|---|
| 1 | hooks | `PostToolUse` receives `tool_input.file_path` on stdin as JSON | `format.sh` |
| 2 | hooks | A matcher made of letters, digits, `_`, `-`, spaces, `,` and `\|` is a list of exact tool names | `Edit\|Write\|NotebookEdit` |
| 3 | tools-reference | The file-writing tools are `Edit`, `Write`, `NotebookEdit`; `MultiEdit` is gone | matcher, audit `OBSOLETE` |
| 4 | hooks | `PostToolUse` cannot block: exit 0 is silent, the tool already ran | `format.sh` always exits 0 |
| 5 | hooks | On `Stop`, exit 2 keeps Claude going; `stop_hook_active` is true on a continuation; cap of 8 in a row | `stop-check.sh` |
| 6 | hooks | Hook types are `command`, `http`, `mcp_tool`, `prompt`, `agent`; a command hook times out after 600 s by default | `timeout` values, audit |
| 7 | hooks | `$CLAUDE_PROJECT_DIR` is the project root in a hook command | `settings.json` |
| 8 | settings | Precedence: managed, command line, project local, shared project, user; list keys are combined; the same hook in two files runs once | no duplicate with the global |
| 9 | settings | `claude doctor` lists rejected settings entries (section `Invalid settings`) | step 6 |
| 10 | memory | `paths` is the only frontmatter field read from a rule; target under 200 lines per `CLAUDE.md` | rules, audit |
| 11 | sub-agents | An agent needs `name` and `description`; a project agent wins over a user agent of the same name | reviewer, name refusal |
| 12 | skills | A personal skill lives in `~/.claude/skills/<name>/SKILL.md` and runs as `/<name>` | this skill |

Not in the docs, observed on 2.1.333: `AskUserQuestion` is unavailable in `claude -p` (hence `--answers`);
`claude plugin validate --strict <dir>` validates the skills inside `<dir>`, not a single skill folder.

## Stack tools

| Tool | Fact | Checked |
|---|---|---|
| gremlins 0.7.0 | Needs Go 1.27. `--diff <ref>` ignores untracked files. JSON report: `mutants_killed`, `mutants_lived`, `mutants_not_covered`, `files[].mutations[].status` in `KILLED`, `LIVED`, `NOT COVERED`, `SKIPPED` | 2026-12-01 |
| StrykerJS 10.1.1 | No git-diff mode: changed files go in `mutate` through a config file (the `--mutate` flag drops glob escaping). Cannot read a tsconfig under TypeScript 7 (stryker-js#6231): use TypeScript 6 | 2026-12-01 |
| cargo-mutants 27.1.0 | `--in-diff` needs `a/` and `b/` prefixes. No threshold: exit 2 on any missed mutant; counts in `mutants.out/outcomes.json` (`caught`, `missed`), survivors in `mutants.out/missed.txt` | 2026-12-01 |
| mutmut 3.9.0 | `mutmut run` exits 0 whatever survives. Keys are `<module>.x_<func>__mutmut_<n>` (`src.` and `.__init__` dropped); `mutmut run "<module>.*"` narrows the run. `mutants/<file>.meta` holds `exit_code_by_key` (0 survived, 5/33 no tests, 1/3/37 killed, 24/-24/36/152/255 timeout) and `source_span_by_key` (first item: line). `mutants/` is a copy of the project: pytest must `--ignore=mutants`, ruff and ty skip it through `.gitignore` | 2026-12-02 |
| ruff 0.17.6, ty 1.0.0, uv 0.11 | `ruff format [--check]`, `ruff check`, `ty check` (exit 1 on an error, 0 on warnings only) skip gitignored paths. `uv run` syncs the venv first; CI uses `uv sync --locked` | 2026-12-02 |
| GitHub Actions | `apply` moves every `uses:` to the latest major at generation time (`gh api repos/<owner>/<repo>/releases/latest`) | each run |
| github/gitignore | `Go.gitignore`, `Node.gitignore`, `Rust.gitignore`, `Python.gitignore` are read with `gh api` at generation time | each run |
