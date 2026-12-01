# shellcheck shell=bash disable=SC2154
report="$out/gremlins.json"
args=(unleash --output "$report")
if [ -n "$base" ]; then
	[ -n "$(changed '\.go$' | grep -v '_test\.go$' || true)" ] || gate 0 0
	# shortcut: gremlins --diff skips untracked files, so a new file not yet added widens the run to the whole module.
	if git ls-files --others --exclude-standard | grep -E '\.go$' | grep -qv '_test\.go$'; then
		echo "mutation: untracked Go files, full run"
	else
		args+=(--diff "$base")
	fi
fi
: >"$report"
gremlins "${args[@]}" >"$out/gremlins.log" 2>&1 || {
	tail -n 30 "$out/gremlins.log" >&2
	exit 1
}
jq -r '.files[]? | .file_name as $f | .mutations[]
	| select(.status == "LIVED" or .status == "NOT COVERED")
	| "survivor \($f):\(.line) \(.type) (\(.status | ascii_downcase))"' "$report"
gate "$(jq '.mutants_killed' "$report")" \
	"$(jq '.mutants_killed + .mutants_lived + .mutants_not_covered' "$report")"
