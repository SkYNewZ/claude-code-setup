# shellcheck shell=bash disable=SC2154
outcomes="$out/mutants.out/outcomes.json"
args=(--output "$out")
if [ -n "$base" ]; then
	diff_file="$out/in.diff"
	# cargo-mutants reads a/ and b/ prefixes only; a user's diff.mnemonicPrefix or diff.noprefix would change them.
	prefixes=(--src-prefix=a/ --dst-prefix=b/)
	git diff "${prefixes[@]}" "$base" -- '*.rs' >"$diff_file"
	git ls-files --others --exclude-standard -- '*.rs' | while IFS= read -r f; do
		git diff "${prefixes[@]}" --no-index -- /dev/null "$f" >>"$diff_file" || true
	done
	[ -s "$diff_file" ] || gate 0 0
	args+=(--in-diff "$diff_file")
fi
# A stale report must not be read as this run's result.
[ ! -f "$outcomes" ] || : >"$outcomes"
rc=0
cargo mutants "${args[@]}" >"$out/cargo-mutants.log" 2>&1 || rc=$?
# 2 and 3 mean missed mutants and timeouts: the gate below decides. Anything else is a broken run.
case "$rc" in 0 | 2 | 3) ;; *)
	tail -n 30 "$out/cargo-mutants.log" >&2
	exit 1
	;;
esac
[ -s "$outcomes" ] || gate 0 0
sed 's/^/survivor /' "$out/mutants.out/missed.txt"
gate "$(jq '.caught' "$outcomes")" "$(jq '.caught + .missed' "$outcomes")"
