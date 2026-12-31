#!/usr/bin/env bash
# Pull the Skills Manager library, then give each agent exactly what the presets below hold.
# Skills deployed by hand stay. Never pushes. Run daily by systemd/claude-code-setup.timer.
set -euo pipefail

PRESETS=("Default" "VCS" "pstack" "UI/UX ProMax")
AGENTS=(claude_code codex antigravity)
# Too big for the library backup (100 MB limit), so installed from their own repository: "name url".
EXTERNAL=("design-taste-frontend https://github.com/Leonxlnx/taste-skill/tree/main/skills/taste-skill")
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/claude-code-setup/skills.json"

agent_flags=()
for agent in "${AGENTS[@]}"; do agent_flags+=(--agent "$agent"); done

skills-manager-cli --json git pull >/dev/null
# A renamed or deleted preset fails here, before anything is taken away.
for preset in "${PRESETS[@]}"; do
	report="$(skills-manager-cli --json presets deploy "$preset" "${agent_flags[@]}")"
	jq -r 'select(.changed_pairs > 0) | "skills: \(.preset_name), \(.changed_pairs) deployment(s) changed"' <<<"$report"
done

# `presets deploy` only adds: a skill that left the presets since the last run is undeployed here.
library="$(skills-manager-cli --json skills list)"
wanted="$(jq -c '[.[] | select(any(.presets[]; IN($ARGS.positional[]))) | .id]' --args "${PRESETS[@]}" <<<"$library")"
previous="$(cat "$STATE" 2>/dev/null || echo '[]')"
dropped="$(jq -r --argjson old "$previous" --argjson new "$wanted" \
	'.[] | select(.id | IN($old[]) and (IN($new[]) | not)) | .id as $id | .name as $name
	| .deployed_to[] | select(IN($ARGS.positional[])) | [$id, ., $name] | @tsv' --args "${AGENTS[@]}" <<<"$library")"
while IFS=$'\t' read -r id agent name; do
	if [ -z "$id" ]; then continue; fi
	skills-manager-cli --json skills undeploy "$id" --agent "$agent" >/dev/null
	echo "skills: $name removed from $agent"
done <<<"$dropped"

mkdir -p "$(dirname "$STATE")"
echo "$wanted" >"$STATE"

for entry in "${EXTERNAL[@]}"; do
	read -r name url <<<"$entry"
	if jq -e --arg name "$name" 'any(.[]; .name == $name)' <<<"$library" >/dev/null; then
		report="$(skills-manager-cli --json skills update "$name")"
		jq -r --arg name "$name" '.. | objects | select(has("held_back_removals")) | "skills: \($name) update held back, local edits"' <<<"$report"
	else
		skills-manager-cli --json skills install "$url" >/dev/null
		echo "skills: $name installed"
	fi
	skills-manager-cli --json skills deploy "$name" "${agent_flags[@]}" >/dev/null
done
