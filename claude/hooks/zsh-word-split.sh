#!/usr/bin/env bash
# The Bash tool runs zsh, which does not split an unquoted $VAR into words: `A="adb -s x"; $A shell` runs a
# program named "adb -s x". Blocks a command that stores several words in a variable and then uses it bare.
input=$(cat)
cmd=$(jq -r '.tool_input.command // empty' <<<"$input")
# Code run by bash or sh splits as usual.
grep -qE '\b(ba)?sh[[:space:]]+(-[a-z]*c|<<|-s)|#!/usr/bin/env bash|#!/bin/(ba)?sh' <<<"$cmd" && exit 0

names=$(grep -oE "(^|[[:space:];&|(])(export[[:space:]]+|local[[:space:]]+)?[A-Za-z_][A-Za-z0-9_]*=(\"[^\"]*[[:space:]][^\"]*\"|'[^']*[[:space:]][^']*')" <<<"$cmd" |
	sed -E 's/^[[:space:];&|(]*(export[[:space:]]+|local[[:space:]]+)?//; s/=.*//' | sort -u)
for n in $names; do
	if grep -qE '(^|[[:space:];&|(`])\$(\{'"$n"'\}|'"$n"')([[:space:];&|)`]|$)' <<<"$cmd"; then
		echo "zsh ne découpe pas \$$n (plusieurs mots dans une chaîne) : il passe tout le contenu de \$$n comme un seul mot. Utiliser un tableau, $n=(cmd arg1 arg2) puis \$$n[@] ou \"\${$n[@]}\", ou \${=$n}." >&2
		exit 2
	fi
done
exit 0
