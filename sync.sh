#!/usr/bin/env bash
# Export ~/.claude into ./claude, sanitized. The export is built and scanned in a temporary directory:
# ./claude is only replaced once every check has passed.
# Usage: ./sync.sh [--check]   (--check runs every check, unpushed commit messages included, and replaces nothing)
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
OUT="$REPO/claude"
PATTERNS="$REPO/.private-patterns"
PUBLIC_SECTIONS="Rules|Locks|Hooks|Disabled tools|Dropped|Lock limits"
PRIVATE_SECTIONS="Accepted risks|Stale memories|Rollback"
REGISTER_COLUMNS="Item|Lock|Added|Review|Proof|Date"
ALWAYS_RULES="pstack-models"
# Machine-specific files: they assume a tool a fresh Mac does not have.
EXCLUDED=(little-snitch-diagnostic.md)
LOCAL_IP='\b(10(\.[0-9]{1,3}){3}|192\.168(\.[0-9]{1,3}){2}|172\.(1[6-9]|2[0-9]|3[01])(\.[0-9]{1,3}){2}|169\.254(\.[0-9]{1,3}){2})\b'
LOCAL_HOST='\b[A-Za-z0-9-]+\.(local|lan|internal|home\.arpa)([^.A-Za-z0-9_-]|$)'
EMAIL='[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}'
# Words a machine name carries that say nothing about its owner.
HOST_WORDS='macbook|imac|mini|studio|pro|air|local|home'

CHECK=false
case "${1:-}" in
"") ;;
--check) CHECK=true ;;
*) echo "Usage: ./sync.sh [--check]" >&2 && exit 1 ;;
esac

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

frontmatter() { awk 'NR == 1 { if ($0 != "---") exit; next } $0 == "---" { exit } { print }' "$1"; }

# Lines of stdin that match a private term: devices and other local-only items are dropped by name.
private_only() { rg -i -f "$PATTERNS" || [ $? -eq 1 ]; }

EXCLUDES=(--exclude .DS_Store --exclude '*.bak-*')
for name in "${EXCLUDED[@]}"; do EXCLUDES+=(--exclude "$name"); done

# -L: a symlink is exported as the file behind it, never as a link whose target path would go unscanned.
cp -L "$SRC/CLAUDE.md" "$SRC/conventional-commits.md" "$SRC/HARNESS-REGISTER.md" "$STAGE/"
for dir in rules docs hooks commands scripts; do
	[ -d "$SRC/$dir" ] || continue
	rsync -aL "${EXCLUDES[@]}" "$SRC/$dir" "$STAGE/"
done
# impeccable-* agents are reinstalled by the impeccable skill.
rsync -aL "${EXCLUDES[@]}" --exclude 'impeccable-*' "$SRC/agents" "$STAGE/"
# .claude-plugin/types ignores itself (its .gitignore is `*`): Claude Code writes it next to each mod.
rsync -aL "${EXCLUDES[@]}" --exclude node_modules --exclude '.claude-plugin/types' "$SRC/mods" "$STAGE/"
while IFS= read -r mod; do rm -r "$STAGE/mods/$mod"; done < <(find "$STAGE/mods" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; | private_only)
if [ -n "$(find "$STAGE" -type l)" ]; then die "a symlink is left in the export"; fi

# Rules without `paths` load in every session: each one is published on purpose.
unknown=""
for f in "$STAGE"/rules/*.md; do
	[ -f "$f" ] || continue
	fm="$(frontmatter "$f")"
	grep -q '^paths:' <<<"$fm" && continue
	grep -qxE "$ALWAYS_RULES" <<<"$(basename "$f" .md)" || unknown="$unknown $(basename "$f")"
done
[ -z "$unknown" ] || die "always-loaded rule not in ALWAYS_RULES (add it, or give it paths):$unknown"

# The register is published by allowlist: an unknown section or column stops the export instead of leaking.
unknown="$(grep -E '^## ' "$STAGE/HARNESS-REGISTER.md" | grep -vxE "## ($PUBLIC_SECTIONS|$PRIVATE_SECTIONS)" || true)"
[ -z "$unknown" ] || die "unknown register section, add it to PUBLIC_SECTIONS or PRIVATE_SECTIONS: $unknown"
# shellcheck disable=SC2016
filter "$STAGE/HARNESS-REGISTER.md" awk -v public="^## ($PUBLIC_SECTIONS)\$" '
	/^## / { skip = ($0 !~ public) }
	!skip'
# The Why column holds dated incidents, quotes and usage counts: only what each item is and when it is reviewed goes out.
# shellcheck disable=SC2016
filter "$STAGE/HARNESS-REGISTER.md" awk '
	function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
	/^\|/ {
		n = split($0, cell, "|")
		if (!table) { table = 1; split("", why); for (i = 2; i < n; i++) if (trim(cell[i]) ~ /^Why/) why[i] = 1 }
		row = ""
		for (i = 2; i < n; i++) if (!(i in why)) row = row "|" cell[i]
		print row "|"
		next
	}
	/^Evidence counts/ { next }
	{ table = 0; print }'
unknown="$(awk '/^\|/ { if (!table) print; table = 1; next } { table = 0 }' "$STAGE/HARNESS-REGISTER.md" |
	tr '|' '\n' | sed 's/^ *//; s/ *$//' | grep -v '^$' | grep -vxE "$REGISTER_COLUMNS" || true)"
[ -z "$unknown" ] || die "unknown register column, add it to REGISTER_COLUMNS or drop it in the filter: $unknown"
# shellcheck disable=SC2016
filter "$STAGE/HARNESS-REGISTER.md" sed -E \
	-e "s/ · \[($PRIVATE_SECTIONS)\]\(#[a-z-]+\)//g" \
	-e 's/memory `[^`]*`/past incident/g' \
	-e 's/`[a-z0-9-]+\/\.claude\/settings\.local\.json`/one project/g'
for name in "${EXCLUDED[@]}"; do filter "$STAGE/HARNESS-REGISTER.md" sed "/${name//./\\.}/d"; done
while IFS= read -r file; do
	# shellcheck disable=SC2016
	filter "$file" sed -E \
		-e 's/Personal Team `[A-Z0-9]{10}`/Personal Team `<TEAM_ID>`/' \
		-e '/^# R[^ ]*f m[^ ]*moire/d'
done < <(find "$STAGE/rules" "$STAGE/hooks" -type f 2>/dev/null)

# Hooks, plugins, marketplaces and mod paths whose name holds a private term are dropped.
DROP="$({
	jq -r '(.hooks // {} | .[][]?.hooks[]?.command // empty), (.enabledPlugins // {} | keys[]),
		(.extraKnownMarketplaces // {} | keys[]), (.env.CLAUDE_CODE_PLUGIN_DIRS // "" | split(":")[])' "$SRC/settings.json"
	jq -r 'keys[]' "$SRC/plugins/known_marketplaces.json"
	jq -r '.plugins | keys[]' "$SRC/plugins/installed_plugins.json"
} | private_only | jq -Rs 'split("\n") | map(select(. != ""))')"

# Machine paths become placeholders; `$HOME/.claude` written in a command is the config dir too.
# shellcheck disable=SC2016
jq --arg dir "$SRC" --arg home "$HOME" --arg brew "$(brew --prefix)" --argjson drop "$DROP" '
	def swap($from; $to): split($from) | join($to);
	def kept: . as $s | $drop | index($s) | not;
	.hooks |= (
		(. // {})
		| map_values(map(select(all(.hooks[]?; .command | kept))))
		| with_entries(select(.value | length > 0))
	)
	| if .enabledPlugins then .enabledPlugins |= with_entries(select(.key | kept)) else . end
	| if .extraKnownMarketplaces then .extraKnownMarketplaces |= with_entries(select(.key | kept)) else . end
	| if .env.CLAUDE_CODE_PLUGIN_DIRS then .env.CLAUDE_CODE_PLUGIN_DIRS |= (split(":") | map(select(kept)) | join(":")) else . end
	# It would name personal connectors, which no scan below knows.
	| del(.deniedMcpServers)
	| if .env.CLAUDE_CODE_PLUGIN_DIRS == "" then del(.env.CLAUDE_CODE_PLUGIN_DIRS) else . end
	| walk(if type == "string"
		then swap($dir; "__CLAUDE_DIR__") | swap("$HOME/.claude/"; "__CLAUDE_DIR__/") | swap($home + "/.claude/"; "__CLAUDE_DIR__/")
			| swap($home; "__HOME__")
			| swap($brew + "/"; "__BREW_PREFIX__/")
		else . end)
' "$SRC/settings.json" >"$STAGE/settings.json"

jq -n --argjson drop "$DROP" \
	--slurpfile markets "$SRC/plugins/known_marketplaces.json" \
	--slurpfile installed "$SRC/plugins/installed_plugins.json" '
	def kept: . as $s | $drop | index($s) | not;
	{
		marketplaces: ($markets[0] | map_values(.source) | with_entries(select(.key | kept))),
		plugins: ($installed[0].plugins | keys | map(select(kept)))
	}' >"$STAGE/plugins.json"

# A path the restored settings point to must ship with the export, or be guarded by `[ ! -f <path> ] ||`.
fail=0
if rg -q '\$HOME/\.claude|~/\.claude' "$STAGE/settings.json"; then
	echo "sync: settings.json names the config dir outside __CLAUDE_DIR__" >&2
	fail=1
fi
# shellcheck disable=SC2016
while IFS=$'\t' read -r ref guarded; do
	[ "$guarded" = true ] && continue
	case "$ref" in __CLAUDE_DIR__/*) [ -e "$STAGE/${ref#__CLAUDE_DIR__/}" ] && continue ;; esac
	echo "sync: settings.json points to a missing path, not shipped and not guarded in the same command: $ref" >&2
	fail=1
done < <(jq -r '.. | strings | . as $s | scan("__(?:CLAUDE_DIR|HOME)__/[^\u0027\" :]+") as $r
	| "\($r)\t\($s | contains("[ ! -f \u0027" + $r + "\u0027 ] ||"))"' "$STAGE/settings.json" | sort -u)

# Names of memory files (8 characters or more, to avoid common words) must not appear in the export.
MEMORIES="$WORK/memory-names"
{ [ ! -d "$SRC/projects" ] || find "$SRC/projects" -path '*/memory/*.md' ! -name MEMORY.md -exec basename {} .md \;; } |
	awk 'length($0) >= 8' | sort -u >"$MEMORIES"

# Who and where this machine is, read at run time so that no script names it.
OWNER="$({ git -C "$REPO" remote get-url origin 2>/dev/null || true; } | sed -nE 's#^.*github\.com[:/]([^/]+)/.*#\1#p')"
IDENTITY="$WORK/identity"
{
	git -C "$REPO" config user.name || true
	git -C "$REPO" config user.email | sed 's/@.*//' || true
	echo "${USER:-}"
	scutil --get LocalHostName 2>/dev/null || true
	id -F 2>/dev/null || true
	echo "$OWNER"
} | { rg -o '\w{4,}' || true; } | tr '[:upper:]' '[:lower:]' | { grep -vxE "$HOST_WORDS" || true; } | sort -u >"$IDENTITY"
git -C "$REPO" config user.email | sed -n 's/^.*@//p' >>"$IDENTITY" || true

MESSAGES="$WORK/commit-messages"
: >"$MESSAGES"
if git -C "$REPO" rev-parse -q --verify '@{u}' >/dev/null; then git -C "$REPO" log --format=%B '@{u}..HEAD' >"$MESSAGES"; fi

report() {
	local label="$1" hits="$2"
	[ -n "$hits" ] || return 0
	echo "sync: $label left in:" >&2
	hits="${hits//$STAGE/(export)}"
	echo "${hits//$MESSAGES/(unpushed commit messages)}" >&2
	fail=1
}

# rg exits 1 on no match and 2 on error (an invalid regex in .private-patterns): an error must not read as clean.
scan() {
	local label="$1" hits rc=0
	shift
	hits=$(rg -l --hidden --no-ignore -g '!.git' -g '!.private-patterns' "$@") || rc=$?
	case "$rc" in
	0) report "$label" "$hits" ;;
	1) ;;
	*)
		echo "sync: the scan for $label failed (rg exit $rc)" >&2
		fail=1
		;;
	esac
}

# The license holder and the repository URL are the two places the owner's name is published on purpose.
identity_scan() {
	local hit file line text hits=""
	while IFS= read -r hit; do
		file="${hit%%:*}" text="${hit#*:}"
		line="${text%%:*}" text="${text#*:}"
		case "$file" in
		"$REPO/LICENSE") [[ "$text" == "Copyright (c) "* ]] && continue ;;
		"$REPO/README.md") text="${text//github.com\/$OWNER\/claude-code-setup/}" ;;
		esac
		if rg -q -i -w -F -f "$IDENTITY" <<<"$text"; then hits="$hits$file:$line"$'\n'; fi
	done < <(rg -n -i -w -F -f "$IDENTITY" --hidden --no-ignore -g '!.git' "$@" || true)
	report "identity term (user, host or account name)" "${hits%$'\n'}"
}

emails() {
	report "e-mail address" "$(rg -n -o "$EMAIL" --hidden --no-ignore -g '!.git' "$@" | rg -v '@example\.(com|org|net)$' | cut -d: -f1,2 || true)"
}

# Ignored files never leave this machine: only tracked and new files are scanned with the export.
REST=() REST_REL="$WORK/rest-files"
while IFS= read -r path; do [ -e "$REPO/$path" ] && REST+=("$REPO/$path") && echo "$path" >>"$REST_REL"; done < <(
	git -C "$REPO" ls-files --cached --others --exclude-standard | grep -v '^claude/'
)
TARGETS=("$STAGE" "${REST[@]}" "$MESSAGES")

scan "absolute home path" '/Users[/]' "${TARGETS[@]}"
scan "private term (see .private-patterns)" -i -f "$PATTERNS" "${TARGETS[@]}"
if [ -s "$MEMORIES" ]; then scan "memory name" -F -f "$MEMORIES" "${TARGETS[@]}"; fi
[ ! -s "$IDENTITY" ] || identity_scan "${TARGETS[@]}"
scan "local network address" -e "$LOCAL_IP" -e "$LOCAL_HOST" "${TARGETS[@]}"
emails "${TARGETS[@]}"
echo "sync: gitleaks $(gitleaks version)"
gitleaks dir "$STAGE" --no-banner --redact || fail=1
rsync -a --files-from="$REST_REL" "$REPO/" "$WORK/rest/"
gitleaks dir "$WORK/rest" --no-banner --redact || fail=1
[ "$fail" -eq 0 ] || die "export refused, ./claude left untouched: fix the source or the filters, then rerun"

if $CHECK; then
	rm -r "$WORK"
	echo "sync: check passed, ./claude untouched"
	exit 0
fi
rsync -a --delete "$STAGE/" "$OUT/"
rm -r "$WORK"
gitleaks dir "$REPO" --no-banner --redact >/dev/null 2>&1 || die "gitleaks hit outside ./claude: run gitleaks dir ."

echo "sync: export clean → $OUT"
