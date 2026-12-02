#!/usr/bin/env bash
# Project harness for Claude Code. Usage: bootstrap.sh <detect|inventory|apply|audit|selftest> [dir] [options]
#   detect [dir]                     what the project is made of (JSON)
#   inventory                        what the global Claude Code setup already provides (JSON)
#   apply [dir] --answers <f.json>   lay the harness down; a file that differs is shown, not replaced
#         [--accept <path>]... [--yes]
#   audit [dir]                      gaps of an equipped project: OBSOLETE, DUPLICATE (with the global), MISSING
#   selftest [dir]                   feed each generated hook a fake payload and check its effect
# The directory defaults to ".". Nothing is ever committed.
set -euo pipefail

SKILL="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONF="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
HASH_BEGIN='# >>> bootstrap (managed block: rerun /bootstrap to update)'
HASH_END='# <<< bootstrap'
MD_BEGIN='<!-- bootstrap:begin (managed block: rerun /bootstrap to update) -->'
MD_END='<!-- bootstrap:end -->'
# shellcheck disable=SC2016
FORMAT_CMD='"$CLAUDE_PROJECT_DIR"/.claude/hooks/format.sh'
# shellcheck disable=SC2016
STOP_CMD='"$CLAUDE_PROJECT_DIR"/.claude/hooks/stop-check.sh'
HAS_FORMAT_HOOK='[.hooks.PostToolUse[]? | (.matcher // "") | select(. == "" or . == "*" or (test("Edit") and test("Write")))] | length > 0'

die() {
	echo "bootstrap: $*" >&2
	exit 2
}
have() { command -v "$1" >/dev/null 2>&1; }
enter() { cd "$1" 2>/dev/null || die "no such directory: $1"; }
frontmatter() { awk 'NR == 1 { if ($0 != "---") exit; next } $0 == "---" { exit } { print }' "$1"; }
sed_safe() { printf '%s' "$1" | sed 's/[&|\\]/\\&/g'; }

# ---------------------------------------------------------------------------------------------- detect

MISSING=""
need() { have "$1" || MISSING="$MISSING$1	$2
"; }
dep() { jq -e --arg d "$1" '(.dependencies // {}) + (.devDependencies // {}) | has($d)' package.json >/dev/null 2>&1; }
need_bin() { # <binary> <package...>: a package.json dependency that is declared but not installed only needs npm ci
	local bin="$1" hint
	shift
	[ ! -x "node_modules/.bin/$bin" ] || return 0
	if dep "${1%@[0-9]*}"; then hint="npm ci"; else hint="npm install -D -E $*"; fi
	MISSING="$MISSING$bin	$hint
"
}

default_branch() {
	local b
	if b=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null); then
		echo "${b#origin/}"
		return
	fi
	for b in main master; do
		if git show-ref -q --verify "refs/heads/$b" 2>/dev/null; then
			echo "$b"
			return
		fi
	done
	git symbolic-ref -q --short HEAD 2>/dev/null || echo main
}

entry() { # <name>: the command that runs target <name>, from the Makefile or the package scripts
	if grep -qE "^$1:" Makefile 2>/dev/null; then
		echo "make $1"
	elif jq -e --arg n "$1" '.scripts[$n]' package.json >/dev/null 2>&1; then
		echo "npm run $1"
	fi
}

detect_json() { # run inside the target directory
	local stacks="" formatter="" linter="" runner="" ci=none verify
	MISSING=""
	if [ -f go.mod ]; then
		stacks="$stacks go"
		formatter=gofmt linter=golangci-lint runner="go test"
		need gofmt "install Go from https://go.dev/dl/"
		need golangci-lint "brew install golangci-lint"
		need gremlins "brew install go-gremlins/tap/gremlins"
	fi
	if [ -f package.json ]; then
		stacks="$stacks typescript"
		if [ -f biome.json ] || [ -f biome.jsonc ] || dep @biomejs/biome; then
			formatter=biome
		elif dep prettier || ls .prettierrc* >/dev/null 2>&1; then
			formatter=prettier
		else
			formatter=biome
		fi
		if dep vitest; then runner=vitest; elif dep jest; then runner=jest; fi
		if [ "$formatter" = biome ]; then linter=biome; elif dep eslint; then linter=eslint; fi
		need npx "brew install node"
		if [ "$formatter" = biome ]; then
			need_bin biome @biomejs/biome
		else
			need_bin prettier prettier
		fi
		need_bin tsc typescript@6
		# StrykerJS 10 cannot read a tsconfig with TypeScript 7 (stryker-mutator/stryker-js#6231).
		if [ "$(jq -r '.version | split(".")[0]' node_modules/typescript/package.json 2>/dev/null || echo 0)" -ge 7 ]; then
			MISSING="${MISSING}typescript<7	npm install -D -E typescript@6 (StrykerJS 10 cannot mutate under TypeScript 7)
"
		fi
		need_bin vitest vitest
		need_bin stryker @stryker-mutator/core @stryker-mutator/vitest-runner
	fi
	if [ -f Cargo.toml ]; then
		stacks="$stacks rust"
		formatter="${formatter:-rustfmt}" linter="${linter:-clippy}" runner="${runner:-cargo test}"
		need cargo "install Rust from https://rustup.rs"
		need rustfmt "rustup component add rustfmt"
		need cargo-clippy "rustup component add clippy"
		need cargo-mutants "cargo install --locked cargo-mutants"
	fi
	if [ -f pyproject.toml ]; then
		stacks="$stacks python"
		formatter="${formatter:-ruff}" linter="${linter:-ruff}" runner="${runner:-pytest}"
		need uv "brew install uv"
		local tool
		for tool in ruff ty pytest mutmut; do
			[ -x ".venv/bin/$tool" ] && continue
			if grep -qE "^[[:space:]]*\"${tool}[^a-z_-]" pyproject.toml; then
				MISSING="$MISSING$tool	uv sync
"
			else
				MISSING="$MISSING$tool	uv add --dev $tool
"
			fi
		done
		[ -f uv.lock ] || MISSING="${MISSING}uv.lock	uv lock
"
	fi
	if [ -d .github/workflows ]; then ci=github; elif [ -f .gitlab-ci.yml ]; then ci=gitlab; fi
	verify=$(entry verify)

	jq -n --arg dir "$PWD" --arg stacks "$stacks" --arg formatter "$formatter" --arg linter "$linter" --arg runner "$runner" \
		--arg base "$(default_branch)" --arg ci "$ci" --arg verify "$verify" --arg mutate "$(entry mutate)" \
		--arg missing "$MISSING" \
		--argjson makefile "$([ -f Makefile ] && echo true || echo false)" \
		--argjson claude_md "$([ -f CLAUDE.md ] && echo true || echo false)" \
		--argjson settings "$([ -f .claude/settings.json ] && echo true || echo false)" \
		--argjson hooks "$([ -d .claude/hooks ] && echo true || echo false)" '
		def opt: if . == "" then null else . end;
		{
			dir: $dir,
			stacks: ($stacks | split(" ") | map(select(. != ""))),
			formatter: ($formatter | opt),
			linter: ($linter | opt),
			test_runner: ($runner | opt),
			makefile: $makefile,
			base: $base,
			ci: $ci,
			verify: ($verify | opt),
			mutate: ($mutate | opt),
			claude: {claude_md: $claude_md, settings: $settings, hooks: $hooks},
			equipped: ($claude_md or $settings or $hooks or $verify != ""),
			missing: ($missing | split("\n") | map(select(. != "") | split("\t") | {tool: .[0], install: .[1]}))
		}'
}

cmd_detect() {
	enter "${1:-.}"
	detect_json
}

# ------------------------------------------------------------------------------------------- inventory

agent_name() { frontmatter "$1" | sed -n 's/^name:[[:space:]]*//p' | head -1; }

agent_names() { # <dir>: one agent name per line
	local f n
	for f in "$1"/*.md; do
		[ -f "$f" ] || continue
		n=$(agent_name "$f")
		echo "${n:-$(basename "$f" .md)}"
	done
}

rules_json() { # <dir>
	local f
	for f in "$1"/*.md; do
		[ -f "$f" ] || continue
		frontmatter "$f" | jq -Rs --arg file "$(basename "$f")" '{
			file: $file,
			paths: [split("\n")[] | select(test("^\\s*-\\s") or test("^paths:\\s*\\S"))
				| sub("^\\s*-\\s*"; "") | sub("^paths:\\s*"; "") | gsub("^[\"\\s]+|[\"\\s]+$"; "")]
		}'
	done | jq -s .
}

cmd_inventory() {
	local settings="$CONF/settings.json" state="$HOME/.claude.json"
	[ -z "${CLAUDE_CONFIG_DIR:-}" ] || state="$CONF/.claude.json"
	[ -f "$settings" ] || settings=/dev/null
	jq -n --arg dir "$CONF" --slurpfile settings "$settings" \
		--argjson headings "$(grep -E '^#{1,2} ' "$CONF/CLAUDE.md" 2>/dev/null | jq -R . | jq -s .)" \
		--argjson rules "$(rules_json "$CONF/rules")" \
		--argjson agents "$(agent_names "$CONF/agents" | jq -R . | jq -s .)" \
		--argjson plugins "$(jq '.plugins | keys' "$CONF/plugins/installed_plugins.json" 2>/dev/null || echo '[]')" \
		--argjson mcp "$(jq '.mcpServers // {} | keys' "$state" 2>/dev/null || echo '[]')" '
		($settings[0] // {}) as $s
		| {
			config_dir: $dir,
			claude_md_headings: $headings,
			rules: $rules,
			agents: $agents,
			hooks: [$s.hooks // {} | to_entries[] | .key as $event | .value[] | (.matcher // "") as $matcher
				| .hooks[]? | {event: $event, matcher: $matcher, command: (.command // "")}],
			allow: ($s.permissions.allow // []),
			plugins: $plugins,
			mcp_servers: $mcp
		}'
}

# ----------------------------------------------------------------------------------------------- apply

block_merge() { # <file> <begin> <end> <block-file>: the file with its managed block replaced, or appended when absent
	if [ -f "$1" ] && grep -qxF -- "$2" "$1"; then
		grep -qxF -- "$3" "$1" || die "$1 has the first line of the managed block but not its last (\"$3\"): restore it, or delete the block"
		awk -v b="$2" -v e="$3" -v blk="$4" '
			$0 == b { while ((getline line < blk) > 0) print line; skip = 1; next }
			$0 == e { skip = 0; next }
			!skip' "$1"
	else
		if [ -s "$1" ]; then
			cat "$1"
			echo
		fi
		cat "$4"
	fi
}

gitignore_template() { # <Name>: github/gitignore's <Name>.gitignore, or nothing with a warning when unreachable
	if [ -n "${BOOTSTRAP_GITIGNORE_DIR:-}" ]; then
		cat "$BOOTSTRAP_GITIGNORE_DIR/$1.gitignore"
	elif [ -z "${BOOTSTRAP_OFFLINE:-}" ]; then
		gh api "repos/github/gitignore/contents/$1.gitignore" -H 'Accept: application/vnd.github.raw' 2>/dev/null ||
			echo "bootstrap: github/gitignore unreachable ($1.gitignore): only the harness lines are written" >&2
	fi
}

pin_actions() { # stdin → stdout: every `uses:` moved to its latest major release, when GitHub answers
	local text repo tag
	text=$(cat)
	if [ -z "${BOOTSTRAP_OFFLINE:-}" ]; then
		for repo in $(printf '%s\n' "$text" | sed -n 's|.*uses: \([^@]*\)@.*|\1|p' | sort -u); do
			tag=$(gh api "repos/$repo/releases/latest" --jq .tag_name 2>/dev/null | sed -n 's/^\(v[0-9]*\).*/\1/p') || true
			[ -z "$tag" ] || text=$(printf '%s\n' "$text" | sed "s|uses: $repo@v[0-9]*|uses: $repo@$tag|")
		done
	fi
	printf '%s\n' "$text"
}

pin_tools() { # stdin → stdout: CI installs the versions that pass locally, when the tool is here to tell
	local gremlins="" golangci="" mutants=""
	! have gremlins || gremlins=$(gremlins --version 2>/dev/null | awk '{ print $3 }')
	! have golangci-lint || golangci=$(golangci-lint version --short 2>/dev/null)
	! have cargo-mutants || mutants=$(cargo mutants --version 2>/dev/null | awk '{ print $2 }')
	sed -E \
		-e "s|(/gremlins)@latest|\\1@${gremlins:+v}${gremlins:-latest}|" \
		-e "s|(/golangci-lint)@latest|\\1@${golangci:+v}${golangci:-latest}|" \
		-e "s|(cargo-mutants)\$|\\1${mutants:+@}$mutants|"
}

same() { # <staged> <existing>: JSON compares by value, the project formatter may have rewritten it
	case "$1" in
	*.json) [ "$(jq -S . "$1" 2>/dev/null)" = "$(jq -S . "$2" 2>/dev/null)" ] ;;
	*) cmp -s "$1" "$2" ;;
	esac
}

cmd_apply() {
	local dir=. answers="" yes=false accepted="
"
	while [ $# -gt 0 ]; do
		case "$1" in
		--answers)
			[ $# -ge 2 ] || die "--answers needs a file"
			answers="$2"
			shift 2
			;;
		--accept)
			[ $# -ge 2 ] || die "--accept needs a path"
			accepted="$accepted$2
"
			shift 2
			;;
		--yes)
			yes=true
			shift
			;;
		-*) die "unknown option: $1" ;;
		*)
			dir="$1"
			shift
			;;
		esac
	done
	[ -n "$answers" ] || answers="$dir/.claude/bootstrap.json"
	[ -f "$answers" ] || die "no answers file: pass --answers <file.json>"
	answers="$(cd "$(dirname "$answers")" && pwd)/$(basename "$answers")"
	enter "$dir"
	git rev-parse --git-dir >/dev/null 2>&1 || die "not a git repository: run git init first"

	local det a stack formatter fmt_write fmt_check work stage block
	det=$(detect_json)
	a=$(jq -S --argjson d "$det" '{
		stack: (.stack // ($d.stacks | if length == 1 then .[0] else null end)),
		formatter: (.formatter // $d.formatter),
		threshold: (.threshold // 80),
		base: (.base // $d.base),
		ci: (.ci // "none"),
		stop_hook: (.stop_hook // false),
		reviewer: (.reviewer // null),
		rules: (.rules // [])
	}' "$answers") || die "answers file is not valid JSON: $answers"
	get() { jq -r "$1" <<<"$a"; }
	stack=$(get .stack)
	[ -d "$SKILL/profiles/$stack" ] ||
		die "unsupported or ambiguous stack \"$stack\": set \"stack\" to go, typescript, rust or python in the answers"
	formatter=$(get .formatter)
	[ "$stack" != typescript ] || [ "$(jq -r '.test_runner // "vitest"' <<<"$det")" = vitest ] ||
		die "this TypeScript project tests with Jest: the TypeScript profile only knows Vitest (make test, Stryker runner)"
	jq -e '[.reviewer.name // "x", .rules[].name] | all(test("^[a-z0-9][a-z0-9-]*$"))' <<<"$a" >/dev/null ||
		die "reviewer and rule names must be lowercase letters, digits and dashes"
	jq -e '[.reviewer.focus // "", (.reviewer.paths // [])[], .base] | all(test("\n") | not)' <<<"$a" >/dev/null ||
		die "reviewer focus, reviewer paths and base must each hold on one line"
	if [ "$formatter" = prettier ]; then
		fmt_write="prettier --write ." fmt_check="prettier --check ."
	else
		fmt_write="biome format --write ." fmt_check="biome ci ."
	fi

	work=$(mktemp -d)
	# shellcheck disable=SC2064
	trap "rm -rf '$work'" EXIT
	stage="$work/stage" block="$work/block"
	mkdir -p "$stage/.claude/hooks" "$stage/scripts"

	{
		echo "$HASH_BEGIN"
		echo "MUTATION_THRESHOLD ?= $(get .threshold)"
		echo "BASE ?= $(get .base)"
		echo ".PHONY: fmt check test build mutate mutate-full verify"
		sed -e "s|__FMT_WRITE__|$fmt_write|" -e "s|__FMT_CHECK__|$fmt_check|" "$SKILL/profiles/$stack/Makefile.frag"
		cat "$SKILL/profiles/Makefile.tail"
		echo "$HASH_END"
	} >"$block"
	block_merge Makefile "$HASH_BEGIN" "$HASH_END" "$block" >"$stage/Makefile"
	if [ -f Makefile ]; then
		block_merge Makefile "$HASH_BEGIN" "$HASH_END" /dev/null | grep -oE '^[a-z-]+:' |
			grep -xFf <(grep -oE '^[a-z-]+:' "$block") |
			sed 's/^/bootstrap: the Makefile already defines /; s/:$/ outside the managed block: rename or remove it/' >&2 || true
	fi

	cat "$SKILL/profiles/mutate.head.sh" "$SKILL/profiles/$stack/mutate.body.sh" >"$stage/scripts/mutate.sh"
	local current=.claude/settings.json own_format=false
	[ -f "$current" ] || current=/dev/null
	# Two format hooks on one event would rewrite the same file at the same time: the project's own one stays alone.
	if jq -e --arg format "$FORMAT_CMD" \
		"($HAS_FORMAT_HOOK) and ([.hooks.PostToolUse[]?.hooks[]?.command] | index(\$format) | not)" "$current" >/dev/null 2>&1; then
		own_format=true
		echo "bootstrap: a PostToolUse hook already covers Edit and Write, format.sh is not added" >&2
	else
		cp "$SKILL/templates/hooks/format.sh" "$stage/.claude/hooks/format.sh"
	fi
	if [ "$(get .stop_hook)" = true ]; then
		cp "$SKILL/templates/hooks/stop-check.sh" "$stage/.claude/hooks/stop-check.sh"
	elif [ -f .claude/hooks/stop-check.sh ]; then
		echo "bootstrap: the Stop hook is off, .claude/hooks/stop-check.sh is no longer used: delete it" >&2
	fi
	chmod +x "$stage/scripts/mutate.sh"
	find "$stage/.claude/hooks" -name '*.sh' -exec chmod +x {} +
	jq -n --slurpfile cur "$current" --argjson global "$(jq '[.hooks // {} | .[][]?.hooks[]?.command // empty]' "$CONF/settings.json" 2>/dev/null || echo '[]')" \
		--arg format "$FORMAT_CMD" --arg stop "$STOP_CMD" --argjson stop_hook "$(get .stop_hook)" \
		--argjson own_format "$own_format" '
		def add($event; $matcher; $cmd; $timeout):
			if ([.hooks[$event][]?.hooks[]?.command] + $global | index($cmd)) then .
			else .hooks[$event] = (.hooks[$event] // []) + [$matcher + {hooks: [{type: "command", command: $cmd, timeout: $timeout}]}]
			end;
		($cur[0] // {})
		| if $own_format then . else add("PostToolUse"; {matcher: "Edit|Write|NotebookEdit"}; $format; 10) end
		| if $stop_hook then add("Stop"; {}; $stop; 120)
			elif .hooks.Stop then
				.hooks.Stop |= map(select(all(.hooks[]?; .command != $stop)))
				| if .hooks.Stop == [] then del(.hooks.Stop) else . end
			else . end' >"$stage/.claude/settings.json" ||
		die ".claude/settings.json is not valid JSON: fix it first"

	if [ "$(get '.reviewer != null')" = true ]; then
		local name
		name="$(get .reviewer.name)-reviewer"
		if agent_names "$CONF/agents" | grep -qxF "$name"; then
			die "agent \"$name\" exists globally and a project agent of that name would shadow it: pick another reviewer name"
		fi
		mkdir -p "$stage/.claude/agents"
		sed -e "s|__NAME__|$(sed_safe "$(get .reviewer.name)")|g" \
			-e "s|__FOCUS__|$(sed_safe "$(get .reviewer.focus)")|g" \
			-e "s|__PATHS__|$(sed_safe "$(get '.reviewer.paths | join(", ")')")|g" \
			"$SKILL/templates/agents/sensitive-reviewer.md" >"$stage/.claude/agents/$name.md"
	fi

	local rule
	while IFS= read -r rule; do
		mkdir -p "$stage/.claude/rules"
		jq -r '"---\npaths:\n" + (.paths | map("  - \"" + . + "\"") | join("\n")) + "\n---\n\n" + .body' <<<"$rule" \
			>"$stage/.claude/rules/$(jq -r .name <<<"$rule").md"
	done < <(jq -c '.rules[]' <<<"$a")

	[ -n "${BOOTSTRAP_OFFLINE:-}" ] ||
		echo "bootstrap: asking GitHub for the gitignore template and action versions (BOOTSTRAP_OFFLINE=1 skips it)" >&2
	if [ "$(get .ci)" = github ]; then
		mkdir -p "$stage/.github/workflows"
		awk -v steps="$SKILL/profiles/$stack/ci.steps" '
			$0 == "__SETUP__" { while ((getline line < steps) > 0) print line; close(steps); next }
			{ print }' "$SKILL/templates/github/verify.yml" |
			sed "s|__BASE__|$(sed_safe "$(get .base)")|" | pin_tools | pin_actions >"$stage/.github/workflows/verify.yml"
	fi

	local template
	case "$stack" in go) template=Go ;; typescript) template=Node ;; python) template=Python ;; *) template=Rust ;; esac
	{
		echo "$HASH_BEGIN"
		echo "reports/mutation/"
		[ "$stack" != typescript ] || echo ".stryker-tmp/"
		[ "$stack" != python ] || echo "mutants/"
		template=$(gitignore_template "$template")
		[ -z "$template" ] || printf '\n# From https://github.com/github/gitignore\n%s\n' "$template"
		echo "$HASH_END"
	} >"$block"
	block_merge .gitignore "$HASH_BEGIN" "$HASH_END" "$block" >"$stage/.gitignore"

	{
		echo "$MD_BEGIN"
		sed -e "s|__BASE__|$(sed_safe "$(get .base)")|" -e "s|__THRESHOLD__|$(get .threshold)|" \
			"$SKILL/templates/claude-md-block.md"
		echo "$MD_END"
	} >"$block"
	if [ -f CLAUDE.md ]; then
		block_merge CLAUDE.md "$MD_BEGIN" "$MD_END" "$block" >"$stage/CLAUDE.md"
	else
		{
			printf '# %s\n\n' "$(basename "$PWD")"
			cat "$block"
		} >"$stage/CLAUDE.md"
	fi

	if [ "$stack" = typescript ]; then
		[ -f stryker.config.json ] || cp "$SKILL/profiles/typescript/stryker.config.json" "$stage/"
		[ "$formatter" != biome ] || [ -f biome.json ] || [ -f biome.jsonc ] ||
			cp "$SKILL/profiles/typescript/biome.json" "$stage/"
	fi
	printf '%s\n' "$a" >"$stage/.claude/bootstrap.json"

	local src rel pending=0
	while IFS= read -r src; do
		rel="${src#"$stage"/}"
		if [ ! -e "$rel" ]; then
			echo "+ $rel"
		elif same "$src" "$rel"; then
			continue
		elif $yes || grep -qxF -- "$rel" <<<"$accepted"; then
			echo "~ $rel"
		else
			echo "? $rel differs and was left untouched (rerun with --accept $rel):"
			diff -u "$rel" "$src" || true
			pending=1
			continue
		fi
		mkdir -p "$(dirname "$rel")"
		cp -p "$src" "$rel"
	done < <(find "$stage" -type f | sort)
	[ "$pending" -eq 0 ] || exit 3
}

# ----------------------------------------------------------------------------------------------- audit

audit_lines() { # run inside the target directory; one finding per line
	local det="$1" inv="$2" s=.claude/settings.json f g name keys verify mutate
	if [ -f "$s" ] && ! jq -e . "$s" >/dev/null 2>&1; then
		echo "OBSOLETE $s: not valid JSON"
	elif [ -f "$s" ]; then
		jq -r --arg s "$s" --argjson g "$inv" '
			(.hooks // {} | to_entries[] | .key as $event | .value[]
				| (select((.matcher // "") | test("MultiEdit"))
					| "OBSOLETE \($s): \($event) matcher \"\(.matcher)\" names MultiEdit, a tool that no longer exists (use Edit|Write|NotebookEdit)"),
				(.hooks[]? | select((.type // "") | IN("command", "http", "mcp_tool", "prompt", "agent") | not)
					| "OBSOLETE \($s): \($event) hook type \"\(.type)\" is not one of command, http, mcp_tool, prompt, agent"),
				(.hooks[]?.command // empty | select(. as $c | $g.hooks | any(.command == $c))
					| "DUPLICATE \($s): this hook already runs from the global settings: \(.)")),
			(.permissions.allow // [] | .[] | select(. as $p | $g.allow | index($p))
				| "DUPLICATE \($s): permission already allowed globally: \(.)")' "$s"
		# shellcheck disable=SC2016
		jq -r '.hooks // {} | .[][]?.hooks[]?.command // empty' "$s" |
			sed -n 's|.*\$CLAUDE_PROJECT_DIR"\{0,1\}/\([^" ]*\).*|\1|p' | sort -u | while IFS= read -r f; do
			[ -x "$f" ] || echo "OBSOLETE $s: hook script $f is missing or not executable"
		done
	fi
	jq -e "$HAS_FORMAT_HOOK" "$s" >/dev/null 2>&1 || echo "MISSING $s: no PostToolUse hook formats files on Edit and Write"

	for f in .claude/hooks/*; do
		[ -f "$f" ] || continue
		for g in "$CONF"/hooks/*; do
			if [ -f "$g" ] && cmp -s "$f" "$g"; then echo "DUPLICATE $f: same content as the global hook $(basename "$g")"; fi
		done
	done
	for f in .claude/agents/*.md; do
		[ -f "$f" ] || continue
		name=$(agent_name "$f")
		if [ -z "$name" ] || ! frontmatter "$f" | grep -q '^description:'; then
			echo "OBSOLETE $f: an agent needs name and description in its frontmatter"
		fi
		if jq -e --arg n "${name:-$(basename "$f" .md)}" '.agents | index($n)' <<<"$inv" >/dev/null; then
			echo "DUPLICATE $f: shadows the global agent of the same name (the project one wins)"
		fi
	done
	for f in .claude/rules/*.md; do
		[ -f "$f" ] || continue
		keys=$(frontmatter "$f" | sed -n 's/^\([A-Za-z_-]*\):.*/\1/p' | grep -vx paths | tr '\n' ' ' || true)
		[ -z "$keys" ] || echo "OBSOLETE $f: paths is the only frontmatter field a rule reads, found: $keys"
		[ ! -f "$CONF/rules/$(basename "$f")" ] || echo "DUPLICATE $f: a global rule has the same name"
	done

	verify=$(jq -r '.verify // empty' <<<"$det")
	mutate=$(jq -r '.mutate // empty' <<<"$det")
	if [ -f CLAUDE.md ]; then
		[ "$(wc -l <CLAUDE.md)" -le 200 ] || echo "OBSOLETE CLAUDE.md: over 200 lines, the documented target"
		if [ -f "$CONF/CLAUDE.md" ]; then
			grep -E '^- .{30,}' "$CONF/CLAUDE.md" | grep -Fxf - CLAUDE.md |
				sed 's/^/DUPLICATE CLAUDE.md: instruction already in the global CLAUDE.md: /' || true
		fi
		[ -z "$verify" ] || grep -qF "$verify" CLAUDE.md || echo "MISSING CLAUDE.md: does not name the verify command ($verify)"
	else
		echo "MISSING CLAUDE.md: no project instructions"
	fi
	[ -n "$verify" ] || echo "MISSING verify: no single verification entry point (a make verify target or a verify script)"
	if [ -z "$mutate" ]; then
		echo "MISSING mutate: no mutation testing entry point"
	elif ! grep -qi threshold scripts/mutate.sh 2>/dev/null &&
		! jq -e '.thresholds.break != null' stryker.config.json >/dev/null 2>&1; then
		echo "MISSING mutate: mutation testing runs without a failing threshold"
	fi
	if [ -d .github/workflows ] && [ -n "$verify" ] && ! grep -rqF "$verify" .github/workflows; then
		echo "MISSING .github/workflows: no workflow runs $verify"
	fi
	jq -r '.missing[] | "MISSING tool \(.tool): \(.install)"' <<<"$det"
	return 0
}

cmd_audit() {
	local out
	enter "${1:-.}"
	out=$(audit_lines "$(detect_json)" "$(cmd_inventory)" | sort)
	if [ -z "$out" ]; then
		echo "audit: no gap"
		return 0
	fi
	printf '%s\n' "$out"
	exit 1
}

# -------------------------------------------------------------------------------------------- selftest

cmd_selftest() {
	enter "${1:-.}"
	local fail=0 hook=.claude/hooks/format.sh stop=.claude/hooks/stop-check.sh f before rc
	local txt=bootstrap-selftest.txt go=bootstrap_selftest.go ts=bootstrap-selftest.ts rs=bootstrap_selftest.rs py=bootstrap_selftest.py
	# shellcheck disable=SC2064
	trap "rm -f '$txt' '$go' '$ts' '$rs' '$py'" EXIT
	verdict() { # <0|other> <label>
		if [ "$1" -eq 0 ]; then
			echo "PASS $2"
		else
			echo "FAIL $2"
			fail=1
		fi
	}
	run_hook() { printf '{"tool_name":"Write","tool_input":{"file_path":"%s"}}' "$PWD/$2" | CLAUDE_PROJECT_DIR="$PWD" "$1"; }
	reformats() { # <file> <badly formatted content> <label>
		printf '%b' "$2" >"$1"
		before=$(cat "$1")
		rc=0
		run_hook "$hook" "$1" || rc=$?
		[ "$rc" -eq 0 ] && [ "$(cat "$1")" != "$before" ]
		verdict $? "$hook reformats a $3 file and exits 0"
	}

	for f in .claude/settings.json .claude/bootstrap.json; do
		[ ! -f "$f" ] || {
			jq -e . "$f" >/dev/null 2>&1
			verdict $? "$f is valid JSON"
		}
	done
	if [ -x "$hook" ]; then
		printf 'a   b\n' >"$txt"
		rc=0
		run_hook "$hook" "$txt" || rc=$?
		[ "$rc" -eq 0 ] && [ "$(cat "$txt")" = 'a   b' ]
		verdict $? "$hook leaves an unmanaged file untouched and exits 0"
		rc=0
		echo '{}' | "$hook" || rc=$?
		verdict "$rc" "$hook exits 0 on a payload without a file"
		if [ -f go.mod ] && have gofmt; then reformats "$go" 'package x\nfunc  F( ) {}\n' Go; fi
		if [ -f Cargo.toml ] && have rustfmt; then reformats "$rs" 'fn  f( ) {}\n' Rust; fi
		if [ -x .venv/bin/ruff ] || have ruff; then reformats "$py" 'x  =  1\n' Python; fi
		if [ -x node_modules/.bin/biome ] || [ -x node_modules/.bin/prettier ]; then
			reformats "$ts" 'export const a   =   1\n' TypeScript
		fi
	else
		verdict 1 "$hook exists and is executable"
	fi
	if [ -x "$stop" ]; then
		rc=0
		echo '{"stop_hook_active":true}' | CLAUDE_PROJECT_DIR="$PWD" "$stop" || rc=$?
		verdict "$rc" "$stop exits 0 when stop_hook_active is true"
	fi
	exit "$fail"
}

# ------------------------------------------------------------------------------------------------ main

have jq || die "jq is required: brew install jq"
cmd="${1:-}"
[ $# -eq 0 ] || shift
case "$cmd" in
detect | inventory | apply | audit | selftest) "cmd_$cmd" "$@" ;;
*)
	sed -n '2,9s/^# \{0,1\}//p' "${BASH_SOURCE[0]}" >&2
	exit 2
	;;
esac
