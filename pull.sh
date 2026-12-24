#!/usr/bin/env bash
# Follow origin/main on a second machine: pull only, then apply ./claude when a new commit arrived.
# The repo wins: a local file that differs is saved as .bak-<timestamp>. Run daily by systemd/claude-code-setup.timer.
set -euo pipefail
unset CLAUDE_CONFIG_DIR

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/claude-code-setup/applied"
STAMP="$(date +%Y%m%d-%H%M%S)"

git -C "$REPO" pull --quiet --ff-only origin main
head="$(git -C "$REPO" rev-parse HEAD)"
applied="$(cat "$STATE" 2>/dev/null || true)"
if [ "$head" = "$applied" ]; then exit 0; fi

if [ -n "$applied" ]; then
	# setup.sh only adds: a file dropped from the repo is set aside here.
	dropped="$(git -C "$REPO" -c core.quotePath=false diff --no-renames --diff-filter=D --name-only "$applied" "$head" -- claude/)"
	while IFS= read -r file; do
		target="$HOME/.claude/${file#claude/}"
		if [ -f "$target" ]; then mv "$target" "$target.bak-$STAMP"; fi
	done <<<"$dropped"
fi
"$REPO/setup.sh" --config-only --force
mkdir -p "$(dirname "$STATE")"
echo "$head" >"$STATE"
echo "pull: applied ${head:0:7}"
