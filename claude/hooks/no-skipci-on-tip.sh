#!/usr/bin/env bash
# Bloque tout push / création de PR-MR par l'agent dès qu'un commit poussé porte
# [skip ci]/[ci skip], quelle que soit la branche (main comprise) et le dépôt visé
# (cwd, `git -C <dir>`, `cd <dir> &&`). Ces commits, L'humain les pousse lui-même.
input=$(cat)
cmd=$(jq -r '.tool_input.command // empty' <<<"$input")
echo "$cmd" | grep -qE '\bgit\b.*\bpush\b|\bgh\b.*\bpr\b.*\bcreate\b|\bglab\b.*\bmr\b.*\bcreate\b' || exit 0

cwd=$(jq -r '.cwd // empty' <<<"$input")
# Every directory the command may push from: the session's cwd, then each
# `git -C <dir>` and `cd <dir>` it names (quotes stripped, ~ expanded).
dirs=("$cwd")
while IFS= read -r d; do
	d=${d//\"/}; d=${d//\'/}; d=${d/#\~/$HOME}
	case "$d" in /*) ;; *) d="$cwd/$d" ;; esac
	dirs+=("$d")
done < <(grep -oE '(git[[:space:]]+-C|\bcd)[[:space:]]+("[^"]+"|'"'"'[^'"'"']+'"'"'|[^[:space:];&|]+)' <<<"$cmd" |
	sed -E 's/^(git[[:space:]]+-C|cd)[[:space:]]+//')

# Pushed sources named in the command (`git push origin main`, `HEAD:refs/heads/x`, `+feat`).
refs=(HEAD)
while IFS= read -r r; do refs+=("$r"); done < <(
	grep -oE '\bpush\b[^;&|]*' <<<"$cmd" | sed -E 's/^push//' | tr ' ' '\n' |
		grep -vE '^(-|$)' | sed -E 's/^\+//; s/:.*$//' | grep -v '^$'
)

for d in "${dirs[@]}"; do
	[ -d "$d" ] || continue
	remotes=$(git -C "$d" remote 2>/dev/null)
	for r in "${refs[@]}"; do
		# `origin` would resolve to origin/HEAD: a remote is not a pushed source.
		grep -qxF -- "$r" <<<"$remotes" && continue
		msg=$(git -C "$d" log -1 --format=%B "$r^{commit}" -- 2>/dev/null) || continue
		if printf '%s' "$msg" | grep -qiE '\[skip ci\]|\[ci skip\]'; then
			echo "Commit poussé ($r dans $d) porteur de [skip ci] : jamais de push par l'agent sur ces commits, quelle que soit la branche. L'humain le pousse lui-même." >&2
			exit 2
		fi
	done
done
exit 0
