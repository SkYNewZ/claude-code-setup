#!/usr/bin/env bash
# Stop: runs `make check` once per state of the working tree. Exit 2 hands the failure back to Claude.
input=$(cat)
[ "$(jq -r '.stop_hook_active // false' <<<"$input" 2>/dev/null)" = true ] && exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
# Only code can break the check: a turn that touched nothing but prose is let through.
git status --porcelain 2>/dev/null | grep -qE '\.(go|rs|tsx?|jsx?|mjs|cjs|json|toml|mod|sum|css)"?$' || exit 0
stamp="$(git rev-parse --git-dir 2>/dev/null)/bootstrap-stop-check" || exit 0
state=$({
	git diff HEAD 2>/dev/null
	git ls-files --others --exclude-standard -z | xargs -0 shasum 2>/dev/null
} | shasum | cut -d' ' -f1)
[ "$state" != "$(cat "$stamp" 2>/dev/null)" ] || exit 0
echo "$state" >"$stamp"
log=$(make check 2>&1) && exit 0
printf '%s\n' "make check failed:" "$log" | tail -n 50 >&2
exit 2
