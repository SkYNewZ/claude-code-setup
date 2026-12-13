#!/usr/bin/env bash
# plugin-updates.sh — détecte (et avec --upgrade applique) les mises à jour des
# skills/plugins Claude Code provenant d'une source externe (GitHub).
#
#   - Plugins de marketplaces   -> compare le clone (pull par la CLI native) à
#                                  l'installé ; applique via `claude plugin update`
#   - Skills autonomes cloné·es -> git direct (~/.claude/skills/*/.git)
#
# Usage: plugin-updates.sh [--upgrade|--selftest]
# ponytail: la CLI native ne sait pas *lister* ce qui est en retard, juste
#           appliquer ; on calcule donc le retard depuis les clones de marketplace.
set -uo pipefail

MODE="${1:-}"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
SKILLS_DIR="$CLAUDE_DIR/skills"
INST="$CLAUDE_DIR/plugins/installed_plugins.json"
KNOWN="$CLAUDE_DIR/plugins/known_marketplaces.json"

c_reset=$'\033[0m'; c_bold=$'\033[1m'; c_grn=$'\033[32m'; c_yel=$'\033[33m'; c_dim=$'\033[2m'
say(){ printf '%s\n' "$*"; }
hdr(){ printf '\n%s%s%s\n' "$c_bold" "$*" "$c_reset"; }

# remote_plugin_version <owner/repo> [ref] -> version du plugin.json amont ("" si illisible)
remote_plugin_version(){
  gh api "repos/$1/contents/.claude-plugin/plugin.json${2:+?ref=$2}" --jq .content 2>/dev/null \
    | base64 -d 2>/dev/null | jq -r '.version // ""' 2>/dev/null
}

# compare_plugin <mpdir> <name> <instver> <instsha>
# echoes "STATE\tCUR\tLATEST", STATE ∈ ok|outdated|incomparable
compare_plugin(){
  local mpdir="$1" name="$2" instver="$3" instsha="$4"
  local mfile="$mpdir/.claude-plugin/marketplace.json"
  local entry; entry="$(jq -c --arg n "$name" '.plugins[]? | select(.name==$n)' "$mfile" 2>/dev/null)"
  [ -n "$entry" ] || { printf 'incomparable\t%s\t-\n' "${instver:-?}"; return; }

  local cur latest
  if [ "$(jq -r '.source|type' <<<"$entry")" = "object" ]; then
    # plugin épinglé sur un sha distant -> compare au gitCommitSha installé
    latest="$(jq -r '.source.sha // ""' <<<"$entry")"; cur="$instsha"
    # source github sans sha épinglé : la version vit dans le plugin.json du dépôt amont
    if [ -z "$latest" ] && [ "$(jq -r '.source.source' <<<"$entry")" = "github" ]; then
      latest="$(remote_plugin_version "$(jq -r '.source.repo' <<<"$entry")" "$(jq -r '.source.ref // ""' <<<"$entry")")"
      cur="$instver"
    fi
  else
    # plugin = sous-dossier du clone -> compare la version du plugin.json
    local spath base; spath="$(jq -r '.source // "./"' <<<"$entry")"; spath="${spath#./}"
    base="$mpdir/${spath%/}"
    latest="$(jq -r '.version // ""' "$base/.claude-plugin/plugin.json" 2>/dev/null)"
    [ -n "$latest" ] || latest="$(jq -r '.version // ""' "$base/plugin.json" 2>/dev/null)"
    cur="$instver"
    # Pas de version semver (ex. plugin versionné par git) : si le marketplace
    # ne contient qu'un plugin, son HEAD == le repo du plugin -> compare au sha.
    if [ -z "$latest" ] && [ -n "$instsha" ] \
       && [ "$(jq '[.plugins[]] | length' "$mfile" 2>/dev/null)" = 1 ]; then
      latest="$(git -C "$mpdir" rev-parse HEAD 2>/dev/null)"; cur="$instsha"
    fi
  fi

  if [ -z "$cur" ] || [ -z "$latest" ] || [ "$cur" = "unknown" ]; then
    printf 'incomparable\t%s\t%s\n' "${cur:-?}" "${latest:-?}"
  elif [ "$cur" = "$latest" ]; then
    printf 'ok\t%s\t%s\n' "$cur" "$latest"
  else
    printf 'outdated\t%s\t%s\n' "$cur" "$latest"
  fi
}

ignored_path(){ [ -n "$1" ] && { [[ "$1" == */.claude/worktrees/* ]] || [ ! -d "$1" ]; }; }

selftest(){
  local t; t="$(mktemp -d)"; trap 'rm -rf "$t"' RETURN
  mkdir -p "$t/mp/.claude-plugin" "$t/mp2/.claude-plugin"
  printf '{"plugins":[{"name":"demo","source":"./"}]}'                 >"$t/mp/.claude-plugin/marketplace.json"
  printf '{"version":"2.0.0"}'                                          >"$t/mp/.claude-plugin/plugin.json"
  printf '{"plugins":[{"name":"shap","source":{"source":"url","sha":"NEW"}}]}' >"$t/mp2/.claude-plugin/marketplace.json"
  local r1 r2 r3 r4 ok=1
  r1="$(compare_plugin "$t/mp"  demo 1.0.0   "")"      # outdated (1.0.0 -> 2.0.0)
  r2="$(compare_plugin "$t/mp"  demo 2.0.0   "")"      # ok
  r3="$(compare_plugin "$t/mp2" shap ""    OLD)"       # outdated (sha)
  r4="$(compare_plugin "$t/mp"  demo unknown "")"      # incomparable
  [ "${r1%%$'\t'*}" = outdated ]     || { say "FAIL r1: $r1"; ok=0; }
  [ "${r2%%$'\t'*}" = ok ]           || { say "FAIL r2: $r2"; ok=0; }
  [ "${r3%%$'\t'*}" = outdated ]     || { say "FAIL r3: $r3"; ok=0; }
  [ "${r4%%$'\t'*}" = incomparable ] || { say "FAIL r4: $r4"; ok=0; }
  # source github sans sha : version lue dans le plugin.json amont (stubbé)
  mkdir -p "$t/mp4/.claude-plugin"
  printf '{"plugins":[{"name":"gh","source":{"source":"github","repo":"o/r"}}]}' >"$t/mp4/.claude-plugin/marketplace.json"
  local r6 r7
  r6="$(remote_plugin_version(){ echo 2.4.2; }; compare_plugin "$t/mp4" gh 2.3.1 abc)"
  r7="$(remote_plugin_version(){ echo 2.4.2; }; compare_plugin "$t/mp4" gh 2.4.2 abc)"
  [ "$r6" = $'outdated\t2.3.1\t2.4.2' ] || { say "FAIL r6: $r6"; ok=0; }
  [ "${r7%%$'\t'*}" = ok ]              || { say "FAIL r7: $r7"; ok=0; }
  # fallback git mono-plugin (best-effort : ignoré si git indisponible)
  mkdir -p "$t/mp3/.claude-plugin"
  printf '{"plugins":[{"name":"g","source":"./"}]}' >"$t/mp3/.claude-plugin/marketplace.json"
  if git -C "$t/mp3" init -q 2>/dev/null \
     && git -C "$t/mp3" -c user.email=t@t -c user.name=t commit -q --allow-empty -m x 2>/dev/null; then
    local r5; r5="$(compare_plugin "$t/mp3" g "" deadbeef)"   # sha installé ≠ HEAD
    [ "${r5%%$'\t'*}" = outdated ] || { say "FAIL r5: $r5"; ok=0; }
  fi
  # filtre projectPath et découpage \x1f avec champs vides
  ignored_path ""                              && { say "FAIL ign user"; ok=0; }
  ignored_path "$t"                            && { say "FAIL ign dir"; ok=0; }
  ignored_path "$t/absent"                     || { say "FAIL ign absent"; ok=0; }
  mkdir -p "$t/p/.claude/worktrees/w"
  ignored_path "$t/p/.claude/worktrees/w"      || { say "FAIL ign worktree"; ok=0; }
  local a b c d e
  IFS=$'\x1f' read -r a b c d e < <(printf '{"x":[{"scope":"local","projectPath":"/p"}]}' \
    | jq -r '.x[] | ["id", .scope, (.version//""), (.gitCommitSha//""), (.projectPath//"")] | join("\u001f")')
  [ "$b|$c|$d|$e" = "local|||/p" ] || { say "FAIL split: $b|$c|$d|$e"; ok=0; }
  [ "$ok" = 1 ] && { say "selftest OK"; return 0; } || return 1
}
[ "$MODE" = "--selftest" ] && { selftest; exit $?; }

UPGRADE=0
[ "$MODE" = "--upgrade" ] && UPGRADE=1
command -v claude >/dev/null || { say "claude introuvable dans le PATH"; exit 1; }
command -v jq     >/dev/null || { say "jq introuvable dans le PATH"; exit 1; }

# ===========================================================================
# 1. Plugins de marketplaces
# ===========================================================================
hdr "Plugins (marketplaces externes)"
say "${c_dim}rafraîchissement des catalogues…${c_reset}"
claude plugin marketplace update >/dev/null 2>&1 \
  || say "${c_yel}!  'claude plugin marketplace update' a échoué (hors-ligne ?)${c_reset}"

n_ok=0; n_out=0; n_unk=0; n_ign=0; upg_lines=""
# \x1f et non \t : IFS fusionne les tabulations consécutives, ce qui décale les champs vides
while IFS=$'\x1f' read -r id scope ver gitsha pp; do
  [ -n "$id" ] || continue
  label="$id${pp:+ [$scope: $pp]}"
  if ignored_path "$pp"; then
    n_ign=$((n_ign+1)); say "  ${c_dim}-${c_reset} $label — ignoré (worktree ou dossier absent)"; continue
  fi
  name="${id%@*}"; mkt="${id##*@}"
  mpdir="$(jq -r --arg m "$mkt" '.[$m].installLocation // empty' "$KNOWN" 2>/dev/null)"
  if [ -z "$mpdir" ] || [ ! -d "$mpdir" ]; then
    n_unk=$((n_unk+1)); say "  ${c_dim}?${c_reset} $label — marketplace introuvable"; continue
  fi
  IFS=$'\t' read -r state cur latest < <(compare_plugin "$mpdir" "$name" "$ver" "$gitsha")
  case "$state" in
    outdated) n_out=$((n_out+1)); say "  ${c_yel}↑${c_reset} $label — ${cur} → ${latest}"
              upg_lines+="$id|$scope|$pp"$'\n' ;;
    ok)       n_ok=$((n_ok+1));  say "  ${c_grn}✓${c_reset} $label — à jour (${cur})" ;;
    *)        n_unk=$((n_unk+1)); say "  ${c_dim}?${c_reset} $label — version ${cur} (comparaison impossible)" ;;
  esac
done < <(jq -r '.plugins | to_entries[] | .key as $id | .value[]
                | [$id, (.scope//"user"), (.version//""), (.gitCommitSha//""), (.projectPath//"")]
                | join("\u001f")' "$INST" 2>/dev/null)
say "  ${c_dim}${n_ok} à jour · ${n_out} en retard · ${n_unk} non comparable·s · ${n_ign} ignoré·s${c_reset}"

if [ "$UPGRADE" = 1 ] && [ -n "$upg_lines" ]; then
  hdr "Mise à jour des plugins"
  while IFS='|' read -r id scope pp; do
    [ -n "$id" ] || continue
    say "  → claude plugin update $id (-s $scope${pp:+, depuis $pp})"
    # local/project : la CLI vise le projet du dossier courant
    (cd "${pp:-.}" && claude plugin update "$id" -s "$scope") 2>&1 | sed 's/^/    /'
  done <<<"$upg_lines"
  say "${c_yel}!  redémarre Claude Code pour appliquer.${c_reset}"
fi

# ===========================================================================
# 2. Skills autonomes clonés en git (hors système de plugins)
# ===========================================================================
hdr "Skills autonomes (clones git)"
found=0; s_out=0
for gitdir in "$SKILLS_DIR"/*/.git; do
  [ -e "$gitdir" ] || continue
  d="${gitdir%/.git}"; name="$(basename "$d")"; found=1
  if ! git -C "$d" rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1; then
    say "  ${c_dim}·${c_reset} $name — pas d'upstream, ignoré"; continue
  fi
  git -C "$d" fetch --quiet 2>/dev/null \
    || { say "  ${c_yel}!${c_reset} $name — fetch échoué"; continue; }
  if [ "$(git -C "$d" rev-parse HEAD)" = "$(git -C "$d" rev-parse '@{u}')" ]; then
    say "  ${c_grn}✓${c_reset} $name — à jour"
  else
    behind="$(git -C "$d" rev-list --count 'HEAD..@{u}' 2>/dev/null || echo '?')"
    s_out=$((s_out+1)); say "  ${c_yel}↑${c_reset} $name — $behind commit(s) de retard"
    if [ "$UPGRADE" = 1 ]; then
      if git -C "$d" pull --ff-only --quiet 2>/dev/null; then say "      → mis à jour"
      else say "      ${c_yel}→ pull --ff-only impossible (divergence locale)${c_reset}"; fi
    fi
  fi
done
[ "$found" = 0 ] && say "  ${c_dim}(aucun)${c_reset}"

# ===========================================================================
hdr "Résumé"
if [ "$UPGRADE" = 1 ]; then
  say "Mises à jour appliquées (redémarrage requis pour les plugins)."
else
  total=$((n_out + s_out))
  if [ "$total" -gt 0 ]; then
    say "${c_yel}$total mise(s) à jour disponible(s).${c_reset} Relance avec ${c_bold}--upgrade${c_reset} pour appliquer."
  else
    say "${c_grn}Tout est à jour.${c_reset}"
  fi
fi
