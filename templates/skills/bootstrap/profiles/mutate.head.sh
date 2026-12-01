#!/usr/bin/env bash
# Mutation testing. `diff` mutates what changed since the base branch, `full` mutates the whole code base.
# Fails under THRESHOLD (percent of mutants killed) and prints each surviving mutant as `survivor file:line`.
set -euo pipefail

mode="${1:-diff}"
threshold="${THRESHOLD:-80}"
out=reports/mutation
mkdir -p "$out"

# A repository with one commit, or without the base branch, has no diff to speak of: everything is new.
base=""
if [ "$mode" = diff ] && [ "$(git rev-list --count HEAD 2>/dev/null || echo 0)" -gt 1 ]; then
	for ref in "origin/${BASE:-main}" "${BASE:-main}"; do
		if base=$(git merge-base "$ref" HEAD 2>/dev/null); then break; fi
		base=""
	done
fi
[ -n "$base" ] || echo "mutation: full run"

changed() { # <extended regex>: changed and untracked files matching it
	{
		git diff --name-only --diff-filter=AMR "$base"
		git ls-files --others --exclude-standard
	} | sort -u | grep -E "$1" || true
}

gate() { # <killed> <total>
	if [ "$2" -eq 0 ]; then
		echo "mutation: nothing to mutate"
		exit 0
	fi
	score=$(($1 * 100 / $2))
	echo "mutation score: $score% ($1/$2 mutants killed, threshold $threshold%)"
	if [ "$score" -lt "$threshold" ]; then
		echo "mutation: below the threshold, kill the survivors listed above with tests" >&2
		exit 1
	fi
}

