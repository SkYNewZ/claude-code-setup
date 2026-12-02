#!/usr/bin/env bash
# End-to-end tests of the bootstrap skill on throwaway projects (Go, TypeScript, Rust, Python, and an existing one).
# Usage: run.sh [--only <case>] [--keep]
# Needs the network once (npm install, uv lock, github/gitignore) and the stack tools; `skill` and `args` also call `claude -p`.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL="$(cd "$HERE/.." && pwd)"
BS="$SKILL/scripts/bootstrap.sh"
CASES="hooks survivors verify nobase idempotent existing audit args gitignore names settings ci skill"
ONLY="" KEEP=false
while [ $# -gt 0 ]; do
	case "$1" in
	--only)
		ONLY="$2"
		shift 2
		;;
	--keep)
		KEEP=true
		shift
		;;
	*)
		echo "usage: run.sh [--only <case>] [--keep]   cases: $CASES" >&2
		exit 2
		;;
	esac
done

ROOT="$(cd "$(mktemp -d)" && pwd -P)"
cleanup() { if $KEEP; then echo "kept: $ROOT"; else rm -rf "$ROOT"; fi; }
trap cleanup EXIT
FG="$ROOT/global" GI="$ROOT/gitignore" LOG="$ROOT/last.log"
KINDS="go typescript rust python existing"

# ------------------------------------------------------------------------------------------- helpers

bs() { CLAUDE_CONFIG_DIR="$FG" BOOTSTRAP_GITIGNORE_DIR="$GI" BOOTSTRAP_OFFLINE=1 "$BS" "$@"; }
commit() { git -C "$1" add -A && git -C "$1" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -qm "$2"; }
reset_fx() { git -C "$1" checkout -q . && git -C "$1" clean -fdq; }
stack_of() { if [ "$1" = existing ]; then echo typescript; else echo "$1"; fi; }

CASE_FAIL=0
t() { # <label> <command...>: one assertion; a failure is reported and the case goes on
	local label="$1"
	shift
	if "$@" >"$LOG" 2>&1; then return 0; fi
	echo "  not ok: $label"
	tail -n 15 "$LOG" | sed 's/^/    /'
	CASE_FAIL=1
}
fails() { ! "$@"; }
exits() { # <code> <command...>
	local want="$1" rc=0
	shift
	"$@" || rc=$?
	[ "$rc" -eq "$want" ]
}
run_to() { # <file> <command...>: run, keep the output, never fail
	local file="$1"
	shift
	"$@" >"$file" 2>&1 || true
}

# ------------------------------------------------------------------------------------------ fixtures

setup_shared() {
	mkdir -p "$FG/hooks" "$FG/agents" "$FG/rules" "$GI"
	# shellcheck disable=SC2016
	jq -n '{permissions: {allow: ["Bash(npm run dev)"]},
		hooks: {PostToolUse: [{matcher: "Edit|Write", hooks: [{type: "command", command: "\"$HOME/.claude/hooks/shared.sh\""}]}]}}' \
		>"$FG/settings.json"
	printf '#!/bin/sh\nexit 0\n' >"$FG/hooks/shared.sh"
	printf -- '---\nname: quality-reviewer\ndescription: global reviewer\n---\n' >"$FG/agents/quality-reviewer.md"
	printf '# Global\n\n- Never fast-forward a merge: always use the no-ff flag.\n' >"$FG/CLAUDE.md"
	local name
	for name in Go Node Rust Python; do
		gh api "repos/github/gitignore/contents/$name.gitignore" -H 'Accept: application/vnd.github.raw' >"$GI/$name.gitignore"
	done
}

write_state() { # <stack> <dir> <base|weak|strong>: source and tests; `weak` leaves a surviving mutant
	local dir="$2" s="$3"
	case "$1" in
	go)
		{
			printf 'package fx\n\nfunc Add(a, b int) int { return a + b }\n'
			[ "$s" = base ] || printf '\nfunc IsAdult(age int) bool { return age >= 18 }\n'
		} >"$dir/calc.go"
		{
			printf 'package fx\n\nimport "testing"\n\nfunc TestAdd(t *testing.T) {\n\tif Add(2, 3) != 5 {\n\t\tt.Fatal("add")\n\t}\n}\n'
			[ "$s" = base ] || printf '\nfunc TestIsAdult(t *testing.T) {\n\tif !IsAdult(30) {\n\t\tt.Fatal("30")\n\t}\n}\n'
			[ "$s" != strong ] || printf '\nfunc TestIsAdultEdges(t *testing.T) {\n\tif !IsAdult(18) || IsAdult(17) {\n\t\tt.Fatal("edges")\n\t}\n}\n'
		} >"$dir/calc_test.go"
		;;
	typescript)
		{
			printf 'export function add(a: number, b: number): number {\n\treturn a + b;\n}\n'
			[ "$s" = base ] || printf '\nexport function isAdult(age: number): boolean {\n\treturn age >= 18;\n}\n'
		} >"$dir/src/calc.ts"
		{
			printf 'import { expect, test } from "vitest";\n'
			if [ "$s" = base ]; then printf 'import { add } from "./calc";\n'; else printf 'import { add, isAdult } from "./calc";\n'; fi
			printf '\ntest("add", () => {\n\texpect(add(2, 3)).toBe(5);\n});\n'
			[ "$s" = base ] || printf '\ntest("adult", () => {\n\texpect(isAdult(30)).toBe(true);\n});\n'
			[ "$s" != strong ] || printf '\ntest("edges", () => {\n\texpect(isAdult(18)).toBe(true);\n\texpect(isAdult(17)).toBe(false);\n});\n'
		} >"$dir/src/calc.test.ts"
		;;
	rust)
		{
			printf 'pub fn add(a: i32, b: i32) -> i32 {\n    a + b\n}\n'
			[ "$s" = base ] || printf '\npub fn is_adult(age: u32) -> bool {\n    age >= 18\n}\n'
			printf '\n#[cfg(test)]\nmod tests {\n    use super::*;\n\n    #[test]\n    fn adds() {\n        assert_eq!(add(2, 3), 5);\n    }\n'
			[ "$s" = base ] || printf '\n    #[test]\n    fn adult() {\n        assert!(is_adult(30));\n    }\n'
			[ "$s" != strong ] || printf '\n    #[test]\n    fn edges() {\n        assert!(is_adult(18));\n        assert!(!is_adult(17));\n    }\n'
			printf '}\n'
		} >"$dir/src/lib.rs"
		;;
	python)
		{
			printf 'def add(a: int, b: int) -> int:\n    return a + b\n'
			[ "$s" = base ] || printf '\n\ndef is_adult(age: int) -> bool:\n    return age >= 18\n'
		} >"$dir/src/fx/calc.py"
		{
			if [ "$s" = base ]; then printf 'from fx.calc import add\n'; else printf 'from fx.calc import add, is_adult\n'; fi
			printf '\n\ndef test_add() -> None:\n    assert add(2, 3) == 5\n'
			[ "$s" = base ] || printf '\n\ndef test_adult() -> None:\n    assert is_adult(30)\n'
			[ "$s" != strong ] || printf '\n\ndef test_edges() -> None:\n    assert is_adult(18)\n    assert not is_adult(17)\n'
		} >"$dir/tests/test_calc.py"
		;;
	esac
}

write_untracked() { # <stack> <dir>: a new file, never added to git, with a test that leaves a survivor
	local dir="$2"
	case "$1" in
	go)
		printf 'package fx\n\nfunc IsMinor(age int) bool { return age < 18 }\n' >"$dir/extra.go"
		printf 'package fx\n\nimport "testing"\n\nfunc TestIsMinor(t *testing.T) {\n\tif !IsMinor(3) {\n\t\tt.Fatal("3")\n\t}\n}\n' >"$dir/extra_test.go"
		;;
	typescript)
		printf 'export function isMinor(age: number): boolean {\n\treturn age < 18;\n}\n' >"$dir/src/extra.ts"
		printf 'import { expect, test } from "vitest";\nimport { isMinor } from "./extra";\n\ntest("minor", () => {\n\texpect(isMinor(3)).toBe(true);\n});\n' >"$dir/src/extra.test.ts"
		;;
	rust)
		printf 'pub fn is_minor(age: u32) -> bool {\n    age < 18\n}\n\n#[cfg(test)]\nmod tests {\n    use super::*;\n\n    #[test]\n    fn minor() {\n        assert!(is_minor(3));\n    }\n}\n' >"$dir/src/extra.rs"
		printf 'pub mod extra;\n\n' | cat - "$dir/src/lib.rs" >"$dir/src/lib.rs.new" && mv "$dir/src/lib.rs.new" "$dir/src/lib.rs"
		;;
	python)
		printf 'def is_minor(age: int) -> bool:\n    return age < 18\n' >"$dir/src/fx/extra.py"
		printf 'from fx.extra import is_minor\n\n\ndef test_minor() -> None:\n    assert is_minor(3)\n' >"$dir/tests/test_extra.py"
		;;
	esac
}

ts_template() { # the npm install is paid once, then cloned
	local tpl="$ROOT/tpl-ts"
	if [ ! -d "$tpl" ]; then
		mkdir -p "$tpl/src"
		printf '{\n\t"name": "fx",\n\t"private": true,\n\t"type": "module"\n}\n' >"$tpl/package.json"
		printf '{\n\t"compilerOptions": {\n\t\t"strict": true,\n\t\t"target": "es2022",\n\t\t"module": "esnext",\n\t\t"moduleResolution": "bundler",\n\t\t"skipLibCheck": true,\n\t\t"noEmit": true\n\t},\n\t"include": ["src"]\n}\n' >"$tpl/tsconfig.json"
		printf 'node_modules/\n' >"$tpl/.gitignore"
		(cd "$tpl" && npm install --silent --no-fund --no-audit -D -E typescript@6 vitest @biomejs/biome \
			@stryker-mutator/core @stryker-mutator/vitest-runner >"$ROOT/npm.log" 2>&1) || {
			tail -n 20 "$ROOT/npm.log" >&2
			echo "npm install failed (if it hung: Little Snitch probably held node -> registry.npmjs.org)" >&2
			exit 1
		}
		(cd "$tpl" && npx biome format --write package.json tsconfig.json >/dev/null 2>&1)
	fi
	echo "$tpl"
}

py_template() { # the lock is resolved once; each fixture builds its own .venv from the uv cache
	local tpl="$ROOT/tpl-py"
	if [ ! -d "$tpl" ]; then
		mkdir -p "$tpl"
		(cd "$tpl" && uv init -q --lib --name fx --no-workspace --vcs none . && uv python pin -q 3.13 &&
			uv add -q --dev --no-sync ruff ty pytest mutmut >"$ROOT/uv.log" 2>&1) || {
			tail -n 20 "$ROOT/uv.log" >&2
			echo "uv lock failed (if it hung: Little Snitch probably held uv -> pypi.org)" >&2
			exit 1
		}
		: >"$tpl/src/fx/__init__.py"
		mkdir -p "$tpl/tests"
		printf '.venv/\n' >"$tpl/.gitignore"
	fi
	echo "$tpl"
}

pre() { # <kind> <dest>: a project with its base commit and no harness
	local kind="$1" dir="$2"
	case "$kind" in
	go)
		mkdir -p "$dir"
		printf 'module example.com/fx\n\ngo 1.27\n' >"$dir/go.mod"
		;;
	rust)
		mkdir -p "$dir/src"
		printf '[package]\nname = "fx"\nversion = "0.1.0"\nedition = "2021"\n' >"$dir/Cargo.toml"
		;;
	typescript | existing)
		cp -Rc "$(ts_template)" "$dir" 2>/dev/null || cp -R "$(ts_template)" "$dir"
		;;
	python)
		cp -R "$(py_template)" "$dir"
		(cd "$dir" && uv sync -q --locked)
		;;
	esac
	write_state "$(stack_of "$kind")" "$dir" base
	if [ "$kind" = existing ]; then
		mkdir -p "$dir/.claude"
		printf 'dev:\n\t@echo dev\n' >"$dir/Makefile"
		printf '{\n\t"permissions": { "allow": ["Bash(npm run build)"] }\n}\n' >"$dir/.claude/settings.json"
	fi
	git -C "$dir" init -q -b main
	commit "$dir" base
}

answers() { # <kind>: path of its answers file
	local file="$ROOT/answers-$1.json"
	[ -f "$file" ] || jq -n --arg stack "$(stack_of "$1")" '{stack: $stack, ci: "github", stop_hook: true,
		reviewer: {name: "billing", paths: ["internal/billing/**"], focus: "money"},
		rules: [{name: "billing", paths: ["internal/billing/**"], body: "Amounts are integer cents."}]}' >"$file"
	echo "$file"
}

fx() { # <kind>: a harnessed project, committed; built once per run
	local dir="$ROOT/fx-$1"
	if [ ! -d "$dir" ]; then
		pre "$1" "$dir"
		bs apply "$dir" --answers "$(answers "$1")" --yes >"$ROOT/apply-$1.log" 2>&1 || {
			cat "$ROOT/apply-$1.log" >&2
			exit 1
		}
		commit "$dir" harness
	fi
	echo "$dir"
}

# --------------------------------------------------------------------------------------------- cases

case_hooks() {
	local kind dir
	for kind in $KINDS; do
		dir=$(fx "$kind")
		run_to "$ROOT/selftest.log" bs selftest "$dir"
		t "$kind: selftest passes" fails grep -q '^FAIL' "$ROOT/selftest.log"
		t "$kind: unmanaged file untouched" grep -q '^PASS .*unmanaged file untouched' "$ROOT/selftest.log"
		t "$kind: a source file is reformatted" grep -q '^PASS .*reformats a' "$ROOT/selftest.log"
		t "$kind: stop hook honours stop_hook_active" grep -q '^PASS .*stop_hook_active' "$ROOT/selftest.log"
		reset_fx "$dir"
	done

	dir=$(fx rust)
	printf 'pub async fn  f( ) {}\n' >"$dir/src/extra.rs"
	printf '{"tool_input":{"file_path":"%s"}}' "$dir/src/extra.rs" | CLAUDE_PROJECT_DIR="$dir" "$dir/.claude/hooks/format.sh"
	t "rust: edition 2021 syntax is formatted" grep -qx 'pub async fn f() {}' "$dir/src/extra.rs"
	# The 2024 style sorts x2 before x10, the 2021 style does not: this proves the edition comes from Cargo.toml.
	sed -i.bak 's/edition = "2021"/edition = "2024"/' "$dir/Cargo.toml" && rm -f "$dir/Cargo.toml.bak"
	printf 'use foo::{x10, x2};\n' >"$dir/src/extra.rs"
	printf '{"tool_input":{"file_path":"%s"}}' "$dir/src/extra.rs" | CLAUDE_PROJECT_DIR="$dir" "$dir/.claude/hooks/format.sh"
	t "rust: the edition is read from Cargo.toml" grep -qx 'use foo::{x2, x10};' "$dir/src/extra.rs"
	reset_fx "$dir"

	dir=$(fx go)
	printf 'package fx\nfunc  Add(a,b int) int {return a+b}\n' >"$dir/calc.go"
	t "stop hook blocks on a broken tree" exits 2 env CLAUDE_PROJECT_DIR="$dir" "$dir/.claude/hooks/stop-check.sh" <<<'{}'
	t "stop hook blocks once per state" exits 0 env CLAUDE_PROJECT_DIR="$dir" "$dir/.claude/hooks/stop-check.sh" <<<'{}'
	rm -f "$dir/.git/bootstrap-stop-check"
	t "stop hook lets go when already continuing" exits 0 env CLAUDE_PROJECT_DIR="$dir" "$dir/.claude/hooks/stop-check.sh" <<<'{"stop_hook_active":true}'
	rm -f "$dir/.git/bootstrap-stop-check"
	reset_fx "$dir"
}

case_survivors() {
	local kind dir
	for kind in $KINDS; do
		dir=$(fx "$kind")
		write_state "$(stack_of "$kind")" "$dir" weak
		t "$kind: make mutate fails on a weak test" fails make -C "$dir" mutate
		run_to "$ROOT/mutate.log" make -C "$dir" mutate
		t "$kind: the survivor is listed as file:line" grep -qE '^survivor [^ ]+:[0-9]+' "$ROOT/mutate.log"
		t "$kind: the score is below the threshold" grep -qE '^mutation score: [0-7]?[0-9]% \([0-9]+/[1-9]' "$ROOT/mutate.log"
		[ "$kind" != python ] || t "python: the survivor points at the mutated line" grep -qE '^survivor src/fx/calc\.py:6 ' "$ROOT/mutate.log"
		reset_fx "$dir"
		write_untracked "$(stack_of "$kind")" "$dir"
		run_to "$ROOT/untracked.log" make -C "$dir" mutate
		t "$kind: a new untracked file is mutated too" grep -qE '^survivor [^ ]*extra[^ ]*:[0-9]+' "$ROOT/untracked.log"
		t "$kind: and fails the gate" fails make -C "$dir" mutate
		reset_fx "$dir"
	done

	dir=$(fx python)
	printf '"""Package."""\n' >"$dir/src/fx/__init__.py"
	run_to "$ROOT/nofunc.log" make -C "$dir" mutate
	t "python: a changed file without functions mutates nothing" grep -qx 'mutation: nothing to mutate' "$ROOT/nofunc.log"
	reset_fx "$dir"
}

case_verify() {
	local kind dir
	for kind in $KINDS; do
		dir=$(fx "$kind")
		write_state "$(stack_of "$kind")" "$dir" strong
		run_to "$ROOT/verify.log" make -C "$dir" verify
		t "$kind: make verify passes" make -C "$dir" verify
		t "$kind: mutants were tested and the score shown" grep -qE '^mutation score: (8[0-9]|9[0-9]|100)% \([1-9][0-9]*/[1-9]' "$ROOT/verify.log"
		reset_fx "$dir"
	done
}

case_nobase() {
	local dir single="$ROOT/single"
	dir=$(fx go)
	write_state go "$dir" strong
	run_to "$ROOT/nobase.log" make -C "$dir" mutate BASE=no-such-branch
	t "unknown base: full run" grep -qx 'mutation: full run' "$ROOT/nobase.log"
	t "unknown base: passes" grep -qE '^mutation score: 100% \([1-9]' "$ROOT/nobase.log"
	reset_fx "$dir"

	pre go "$single"
	bs apply "$single" --answers "$(answers go)" --yes >/dev/null 2>&1
	git -C "$single" add -A
	git -C "$single" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -q --amend -m only
	run_to "$ROOT/single.log" make -C "$single" mutate
	t "single commit: full run" grep -qx 'mutation: full run' "$ROOT/single.log"
	t "single commit: passes" make -C "$single" mutate
}

case_idempotent() {
	local kind dir
	for kind in $KINDS; do
		dir=$(fx "$kind")
		run_to "$ROOT/again.log" bs apply "$dir" --answers "$(answers "$kind")" --yes
		t "$kind: a second apply writes nothing" fails grep -qE '^[+~?] ' "$ROOT/again.log"
		t "$kind: the tree is unchanged" test -z "$(git -C "$dir" status --porcelain)"
		t "$kind: apply reruns from the recorded answers" bs apply "$dir"
		t "$kind: the tree is still unchanged" test -z "$(git -C "$dir" status --porcelain)"
	done
}

case_existing() {
	local dir="$ROOT/existing-raw" commits
	pre existing "$dir"
	commits=$(git -C "$dir" rev-list --count HEAD)
	t "apply stops with pending files" exits 3 bs apply "$dir" --answers "$(answers existing)"
	run_to "$ROOT/pending.log" bs apply "$dir" --answers "$(answers existing)"
	t "the Makefile diff is shown" grep -q '^? Makefile differs' "$ROOT/pending.log"
	t "the settings diff is shown" grep -q '^? .claude/settings.json differs' "$ROOT/pending.log"
	t "a unified diff is printed" grep -q '^+verify: check test mutate build' "$ROOT/pending.log"
	t "existing files are left untouched" git -C "$dir" diff --quiet -- Makefile .claude/settings.json .gitignore
	t "nothing is committed" test "$(git -C "$dir" rev-list --count HEAD)" = "$commits"
	t "accepted files are written" bs apply "$dir" --answers "$(answers existing)" \
		--accept Makefile --accept .claude/settings.json --accept .gitignore
	t "the existing target survives" grep -qx 'dev:' "$dir/Makefile"
	t "the existing permission survives" jq -e '.permissions.allow == ["Bash(npm run build)"]' "$dir/.claude/settings.json"
	t "the format hook is added" jq -e '.hooks.PostToolUse[0].matcher == "Edit|Write|NotebookEdit"' "$dir/.claude/settings.json"
	t "still nothing committed" test "$(git -C "$dir" rev-list --count HEAD)" = "$commits"

	t "the Stop hook was wired" jq -e '.hooks.Stop | length == 1' "$dir/.claude/settings.json"
	jq '.stop_hook = false' "$(answers existing)" >"$ROOT/answers-nostop.json"
	t "apply with the Stop hook off" bs apply "$dir" --answers "$ROOT/answers-nostop.json" --yes
	t "the Stop hook is unwired" jq -e '.hooks | has("Stop") | not' "$dir/.claude/settings.json"

	local own="$ROOT/own-format"
	pre existing "$own"
	# shellcheck disable=SC2016
	jq -n '{hooks: {PostToolUse: [{matcher: "Edit|Write", hooks: [{type: "command", command: "\"$CLAUDE_PROJECT_DIR\"/tools/fmt.sh"}]}]}}' \
		>"$own/.claude/settings.json"
	t "apply on a project with its own format hook" bs apply "$own" --answers "$(answers existing)" --yes
	t "no second format hook is added" jq -e '.hooks.PostToolUse | length == 1' "$own/.claude/settings.json"
	t "format.sh is not laid down" test ! -e "$own/.claude/hooks/format.sh"

	grep -vx '# <<< bootstrap' "$dir/Makefile" >"$dir/Makefile.cut"
	mv "$dir/Makefile.cut" "$dir/Makefile"
	t "a block without its last line is refused" exits 2 bs apply "$dir" --answers "$(answers existing)" --yes
}

case_audit() {
	local dir="$ROOT/audit-raw" kind
	pre existing "$dir"
	# shellcheck disable=SC2016
	jq -n '{permissions: {allow: ["Bash(npm run dev)"]},
		hooks: {PostToolUse: [{matcher: "Edit|MultiEdit", hooks: [{type: "command", command: "\"$HOME/.claude/hooks/shared.sh\""}]}]}}' \
		>"$dir/.claude/settings.json"
	mkdir -p "$dir/.claude/agents"
	cp "$FG/agents/quality-reviewer.md" "$dir/.claude/agents/"
	printf '# fx\n\n- Never fast-forward a merge: always use the no-ff flag.\n' >"$dir/CLAUDE.md"
	run_to "$ROOT/audit.log" bs audit "$dir"
	t "audit of a half-equipped project fails" exits 1 bs audit "$dir"
	t "obsolete: MultiEdit matcher" grep -q '^OBSOLETE .*MultiEdit' "$ROOT/audit.log"
	t "duplicate: hook already global" grep -q '^DUPLICATE .*already runs from the global settings' "$ROOT/audit.log"
	t "duplicate: permission already global" grep -q '^DUPLICATE .*permission already allowed globally' "$ROOT/audit.log"
	t "duplicate: agent shadows the global one" grep -q '^DUPLICATE .*shadows the global agent' "$ROOT/audit.log"
	t "duplicate: instruction already global" grep -q '^DUPLICATE CLAUDE.md' "$ROOT/audit.log"
	t "missing: verify entry point" grep -q '^MISSING verify' "$ROOT/audit.log"
	t "missing: mutation entry point" grep -q '^MISSING mutate' "$ROOT/audit.log"
	t "audit writes nothing" test -z "$(git -C "$dir" status --porcelain -- . ':!.claude' ':!CLAUDE.md')"
	for kind in $KINDS; do
		t "$kind: fresh bootstrap output has no gap" bs audit "$(fx "$kind")"
	done
}

case_args() {
	local dir
	dir=$(fx go)
	t "detect defaults to the current directory" test "$(cd "$dir" && bs detect)" = "$(bs detect "$dir")"
	t "audit defaults to the current directory" test "$(cd "$dir" && bs audit)" = "$(bs audit "$dir")"
	t "an unknown subcommand prints the usage" exits 2 bs nope
	(cd "$dir" && claude -p "/bootstrap detect" --model haiku </dev/null >"$ROOT/skill-detect.log" 2>&1) || true
	# The model may indent the JSON or wrap it in a sentence: keep what lies between the first { and the last }.
	perl -0777 -ne 'print $1 if /(\{.*\})/s' "$ROOT/skill-detect.log" >"$ROOT/skill-detect.json"
	t "/bootstrap detect prints the script's JSON" test "$(jq -S . "$ROOT/skill-detect.json")" = "$("$BS" detect "$dir" | jq -S .)"
	t "/bootstrap detect writes nothing" test -z "$(git -C "$dir" status --porcelain)"
}

case_gitignore() {
	local dir before
	dir=$(fx go)
	t "new project: harness lines" grep -qx 'reports/mutation/' "$dir/.gitignore"
	t "new project: every line of github/gitignore Go.gitignore" test -z "$(grep -vxFf "$dir/.gitignore" "$GI/Go.gitignore" | grep -v '^$')"
	dir=$(fx existing)
	t "existing project: original line kept first" test "$(head -n 1 "$dir/.gitignore")" = node_modules/
	t "existing project: block appended at the end" test "$(tail -n 1 "$dir/.gitignore")" = '# <<< bootstrap'
	t "existing project: Node.gitignore inside the block" test -z "$(grep -vxFf "$dir/.gitignore" "$GI/Node.gitignore" | grep -v '^$')"
	before=$(shasum <"$dir/.gitignore")
	bs apply "$dir" --answers "$(answers existing)" --yes >/dev/null 2>&1
	t "existing project: unchanged by a second pass" test "$(shasum <"$dir/.gitignore")" = "$before"
	t "existing project: still one block" test "$(grep -c '^# >>> bootstrap' "$dir/.gitignore")" = 1
}

case_names() {
	local dir="$ROOT/names" file="$ROOT/answers-shadow.json"
	pre go "$dir"
	jq -n '{stack: "go", reviewer: {name: "quality", paths: ["**"], focus: "everything"}}' >"$file"
	run_to "$ROOT/names.log" bs apply "$dir" --answers "$file" --yes
	t "a reviewer named like a global agent is refused" exits 2 bs apply "$dir" --answers "$file" --yes
	t "the refusal says why" grep -q 'would shadow it' "$ROOT/names.log"
	t "nothing was written" test -z "$(git -C "$dir" status --porcelain)"

	jq -n '{stack: "go", rules: [{name: "../x", paths: ["**"], body: "x"}]}' >"$file"
	t "a rule name that is a path is refused" exits 2 bs apply "$dir" --answers "$file" --yes

	local jest="$ROOT/jest"
	mkdir -p "$jest"
	printf '{"devDependencies": {"jest": "30.0.0"}}\n' >"$jest/package.json"
	git -C "$jest" init -q -b main
	jq -n '{stack: "typescript"}' >"$file"
	run_to "$ROOT/jest.log" bs apply "$jest" --answers "$file" --yes
	t "a Jest project is refused" grep -q 'only knows Vitest' "$ROOT/jest.log"
	t "and nothing is written there" test ! -e "$jest/Makefile"
}

case_settings() {
	local kind dir bad="$ROOT/bad-settings"
	mkdir -p "$bad/.claude"
	printf '{"permissions":{"allow":"oops"}}' >"$bad/.claude/settings.json"
	(cd "$bad" && claude doctor </dev/null >"$ROOT/doctor-bad.log" 2>&1) || true
	if grep -q 'Invalid settings' "$ROOT/doctor-bad.log"; then
		for kind in $KINDS; do
			dir=$(fx "$kind")
			t "$kind: claude doctor runs" eval "(cd '$dir' && claude doctor </dev/null >'$ROOT/doctor.log' 2>&1)"
			t "$kind: claude doctor rejects no settings entry" fails grep -q 'Invalid settings' "$ROOT/doctor.log"
		done
	else
		echo "  note: claude doctor did not flag an invalid settings file here, falling back to a jq shape check"
		for kind in $KINDS; do
			t "$kind: settings hooks have the documented shape" jq -e '.hooks | to_entries | all(.value | all(.hooks | all(.type == "command" and (.command | type) == "string")))' "$(fx "$kind")/.claude/settings.json"
		done
	fi
}

case_ci() {
	local kind dir
	for kind in $KINDS; do
		dir=$(fx "$kind")
		if command -v actionlint >/dev/null; then
			t "$kind: the workflow passes actionlint" actionlint "$dir/.github/workflows/verify.yml"
		fi
		t "$kind: no action is left on a placeholder" fails grep -q '__' "$dir/.github/workflows/verify.yml"
	done
	t "go: CI installs the local gremlins version" grep -qE 'gremlins@v[0-9]+\.' "$(fx go)/.github/workflows/verify.yml"
	t "go: CI installs the local golangci-lint version" grep -qE 'golangci-lint@v[0-9]+\.' "$(fx go)/.github/workflows/verify.yml"
	t "rust: CI installs the local cargo-mutants version" grep -qE 'cargo-mutants@[0-9]+\.' "$(fx rust)/.github/workflows/verify.yml"

	dir=$(fx typescript)
	jq '. + {mutate: ["app/**/*.ts", "!app/**/*.test.ts"]}' "$dir/stryker.config.json" >"$dir/stryker.tmp" && mv "$dir/stryker.tmp" "$dir/stryker.config.json"
	write_state typescript "$dir" weak
	run_to "$ROOT/scope.log" make -C "$dir" mutate
	t "typescript: the diff scope follows the config's mutate globs" grep -q 'outside (app) are not mutated' "$ROOT/scope.log"
	t "typescript: nothing in scope, nothing mutated" grep -qx 'mutation: nothing to mutate' "$ROOT/scope.log"
	reset_fx "$dir"
}

case_skill() { # the skill itself, headless, against the real global setup; SKILL_KINDS narrows the run
	local kind dir
	for kind in ${SKILL_KINDS:-$KINDS}; do
		dir="$ROOT/skill-$kind"
		pre "$kind" "$dir"
		# Headless, nobody approves a prompt: the skill's own files are readable up front; its frontmatter allows the script.
		(cd "$dir" && claude -p "/bootstrap --answers $(answers "$kind")" --permission-mode acceptEdits --model sonnet \
			--add-dir "$SKILL" "$ROOT" \
			--allowedTools "Bash(make:*)" "Bash(claude:*)" "Bash(git status:*)" "Bash(git diff:*)" \
			"WebFetch(domain:code.claude.com)" Skill \
			</dev/null >"$ROOT/skill-$kind.log" 2>&1) || true
		t "$kind: the skill laid the harness down" test -x "$dir/scripts/mutate.sh"
		t "$kind: make verify passes" make -C "$dir" verify
		t "$kind: CLAUDE.md exists" test -f "$dir/CLAUDE.md"
		t "$kind: CLAUDE.md is at most 60 lines" test "$(wc -l <"$dir/CLAUDE.md")" -le 60
		t "$kind: CLAUDE.md names make verify" grep -q 'make verify' "$dir/CLAUDE.md"
		t "$kind: no gap left" "$BS" audit "$dir"
		t "$kind: nothing committed" test "$(git -C "$dir" rev-list --count HEAD)" = 1
	done
	[ ! -f "$ROOT/skill-existing.log" ] || t "existing: the gaps were reported" grep -q 'MISSING' "$ROOT/skill-existing.log"
}

# ---------------------------------------------------------------------------------------------- main

setup_shared
failed=0
for c in $CASES; do
	[ -z "$ONLY" ] || [ "$ONLY" = "$c" ] || continue
	CASE_FAIL=0
	"case_$c"
	if [ "$CASE_FAIL" -eq 0 ]; then
		echo "PASS $c"
	else
		echo "FAIL $c"
		failed=1
	fi
done
if [ "$failed" -eq 0 ]; then echo "ALL PASS"; else exit 1; fi
