#!/usr/bin/env bash
# Export ~/.claude into ./claude, sanitized. The export is built and scanned in a temporary directory:
# ./claude is only replaced once every check has passed.
# Usage: ./sync.sh
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
OUT="$REPO/claude"
PATTERNS="$REPO/.private-patterns"
PUBLIC_SECTIONS="Rules|Locks|Hooks|Disabled tools|Dropped|Lock limits"
PRIVATE_SECTIONS="Accepted risks|Stale memories"

die() {
	echo "sync: $*" >&2
	exit 1
}

for tool in jq rsync rg gitleaks brew; do
	command -v "$tool" >/dev/null || die "missing tool: $tool"
done
[ -s "$PATTERNS" ] || die ".private-patterns is missing or empty (one regex per line, never committed)"
if rg -q '^\s*$' "$PATTERNS"; then die ".private-patterns has a blank line: it would match every file"; fi

WORK="$(mktemp -d)"
STAGE="$WORK/claude"
mkdir "$STAGE"

filter() {
	local file="$1"
	shift
	"$@" <"$file" >"$file.tmp"
	# cat, not mv: the file keeps its mode.
	cat "$file.tmp" >"$file"
	rm "$file.tmp"
}

# -L: a symlink is exported as the file behind it, never as a link whose target path would go unscanned.
cp -L "$SRC/CLAUDE.md" "$SRC/conventional-commits.md" "$SRC/HARNESS-REGISTER.md" "$STAGE/"
for dir in rules docs hooks commands scripts; do
	[ -d "$SRC/$dir" ] || continue
	rsync -aL --exclude .DS_Store --exclude '*.bak-*' "$SRC/$dir" "$STAGE/"
done
# impeccable-* agents are reinstalled by the impeccable skill.
rsync -aL --exclude .DS_Store --exclude '*.bak-*' --exclude 'impeccable-*' "$SRC/agents" "$STAGE/"
# .claude-plugin/types ignores itself (its .gitignore is `*`): Claude Code writes it next to each mod.
rsync -aL --exclude .DS_Store --exclude '*.bak-*' --exclude node_modules --exclude '.claude-plugin/types' \
	"$SRC/mods" "$STAGE/"
if [ -n "$(find "$STAGE" -type l)" ]; then die "a symlink is left in the export"; fi

# The register is published by allowlist: an unknown section stops the export instead of leaking.
unknown="$(grep -E '^## ' "$STAGE/HARNESS-REGISTER.md" | grep -vxE "## ($PUBLIC_SECTIONS|$PRIVATE_SECTIONS)" || true)"
[ -z "$unknown" ] || die "unknown register section, add it to PUBLIC_SECTIONS or PRIVATE_SECTIONS: $unknown"
# shellcheck disable=SC2016
filter "$STAGE/HARNESS-REGISTER.md" awk -v public="^## ($PUBLIC_SECTIONS)\$" '
	/^## / { skip = ($0 !~ public) }
	!skip'
# shellcheck disable=SC2016
filter "$STAGE/HARNESS-REGISTER.md" sed -E \
	-e "s/ · \[($PRIVATE_SECTIONS)\]\(#[a-z-]+\)//g" \
	-e 's/memory `[^`]*`/past incident/g' \
	-e 's/`[a-z0-9-]+\/\.claude\/settings\.local\.json`/one project/g'
while IFS= read -r file; do
	# shellcheck disable=SC2016
	filter "$file" sed -E \
		-e 's/Personal Team `[A-Z0-9]{10}`/Personal Team `<TEAM_ID>`/' \
		-e '/^# R[^ ]*f m[^ ]*moire/d'
done < <(find "$STAGE/rules" "$STAGE/hooks" -type f 2>/dev/null)

# Hooks of a device that only exists on the source Mac are dropped; machine paths become placeholders.
jq --arg dir "$SRC" --arg home "$HOME" --arg brew "$(brew --prefix)" '
	def swap($from; $to): split($from) | join($to);
	.hooks |= (
		(. // {})
		| map_values(map(select(any(.hooks[]?; .command | test("tc001-radar")) | not)))
		| with_entries(select(.value | length > 0))
	)
	| walk(if type == "string"
		then swap($dir; "__CLAUDE_DIR__") | swap($home; "__HOME__") | swap($brew + "/"; "__BREW_PREFIX__/")
		else . end)
' "$SRC/settings.json" >"$STAGE/settings.json"

jq -n \
	--slurpfile markets "$SRC/plugins/known_marketplaces.json" \
	--slurpfile installed "$SRC/plugins/installed_plugins.json" '
	{
		marketplaces: ($markets[0] | map_values(.source)),
		plugins: ($installed[0].plugins | keys)
	}' >"$STAGE/plugins.json"

# Names of memory files (8 characters or more, to avoid common words) must not appear in the export.
MEMORIES="$WORK/memory-names"
find "$SRC/projects" -path '*/memory/*.md' ! -name MEMORY.md -exec basename {} .md \; 2>/dev/null |
	awk 'length($0) >= 8' | sort -u >"$MEMORIES"

# rg exits 1 on no match and 2 on error (an invalid regex in .private-patterns): an error must not read as clean.
scan() {
	local label="$1" hits rc=0
	shift
	hits=$(rg -l --hidden --no-ignore -g '!.git' -g '!.private-patterns' "$@") || rc=$?
	case "$rc" in
	1) return 0 ;;
	0)
		echo "sync: $label left in:" >&2
		echo "${hits//$STAGE/(export)}" >&2
		;;
	*) echo "sync: the scan for $label failed (rg exit $rc)" >&2 ;;
	esac
	fail=1
}

# The staged export replaces ./claude in the scan: the previous export is about to be overwritten.
REST=()
while IFS= read -r path; do REST+=("$path"); done < <(
	find "$REPO" -mindepth 1 -maxdepth 1 ! -name .git ! -name claude ! -name .private-patterns
)

fail=0
scan "absolute home path" '/Users[/]' "$STAGE" "${REST[@]}"
scan "private term (see .private-patterns)" -i -f "$PATTERNS" "$STAGE" "${REST[@]}"
if [ -s "$MEMORIES" ]; then scan "memory name" -F -f "$MEMORIES" "$STAGE"; fi
echo "sync: gitleaks $(gitleaks version)"
gitleaks dir "$STAGE" --no-banner --redact || fail=1
[ "$fail" -eq 0 ] || die "export refused, ./claude left untouched: fix the source or the filters, then rerun"

rsync -a --delete "$STAGE/" "$OUT/"
rm -r "$WORK"
gitleaks dir "$REPO" --no-banner --redact >/dev/null 2>&1 || die "gitleaks hit outside ./claude: run gitleaks dir ."

echo "sync: export clean → $OUT"
