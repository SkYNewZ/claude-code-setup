# shellcheck shell=bash disable=SC2154
config=stryker.config.json
report="$out/mutation.json"
if [ -n "$base" ]; then
	# Same scope as a full run: the top directories of the config's `mutate` globs, or Stryker's default (src, lib).
	# A changed script or e2e helper is then not mutated.
	dirs=$(jq -r '[.mutate // [] | .[] | select(startswith("!") | not) | split("/")[0]] | unique | join("|")' "$config")
	case "$dirs" in "" | *[!A-Za-z0-9_.\|-]*) dirs="src|lib" ;; esac
	files=$(changed "^($dirs)/.*\.(ts|tsx)\$" | grep -vE '\.(test|spec)\.tsx?$|\.d\.ts$' || true)
	outside=$(changed '\.(ts|tsx)$' | grep -vcE "^($dirs)/" || true)
	[ "$outside" -eq 0 ] || echo "mutation: $outside changed TypeScript file(s) outside ($dirs) are not mutated"
	[ -n "$files" ] || gate 0 0
	# Stryker reads `mutate` entries as globs and its --mutate flag drops the escaping: pass them through a config file.
	config="$out/stryker.diff.json"
	printf '%s\n' "$files" | sed 's/[][(){}*?!+@]/[&]/g' | jq -R . |
		jq -s --slurpfile base stryker.config.json '$base[0] + {mutate: .}' >"$config"
fi
: >"$report"
npx stryker run "$config" >"$out/stryker.log" 2>&1 || {
	tail -n 30 "$out/stryker.log" >&2
	exit 1
}
[ -s "$report" ] || {
	echo "mutation: Stryker wrote no $report: stryker.config.json needs the json reporter with that fileName" >&2
	exit 1
}
jq -r '.files | to_entries[] | .key as $f | .value.mutants[]
	| select(.status == "Survived" or .status == "NoCoverage")
	| "survivor \($f):\(.location.start.line) \(.mutatorName) (\(.status | ascii_downcase))"' "$report"
count() { jq "[.files[].mutants[] | select(.status | test(\"^($1)\$\"))] | length" "$report"; }
gate "$(count 'Killed|Timeout')" "$(count 'Killed|Timeout|Survived|NoCoverage')"
