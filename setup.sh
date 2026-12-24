#!/usr/bin/env bash
# Restore this Claude Code setup. Safe to rerun: an existing file that differs is backed up first.
# Usage: ./setup.sh [--config-only] [--force]
#   --config-only   only the configuration (no Homebrew, plugins or git config); also runs on Linux
#   --force         replace existing files that differ without asking
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$REPO/claude"
DEST="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
SHARED="$HOME/.agents/AGENTS.md"
STAMP="$(date +%Y%m%d-%H%M%S)"
CONFIG_ONLY=false
FORCE=false

for arg in "$@"; do
	case "$arg" in
	--config-only) CONFIG_ONLY=true ;;
	--force) FORCE=true ;;
	*)
		echo "Usage: ./setup.sh [--config-only] [--force]" >&2
		exit 1
		;;
	esac
done

step() { printf '\n==> %s\n' "$1"; }
warn() { printf '  ! %s\n' "$1" >&2; }
have() { command -v "$1" >/dev/null 2>&1; }

backup() {
	cp -p "$1" "$1.bak-$STAMP"
	warn "$1 existed: saved as $(basename "$1").bak-$STAMP"
}

install_file() {
	local src="$1" dst="$2"
	if [ -f "$dst" ] && cmp -s "$src" "$dst"; then return; fi
	if [ -f "$dst" ]; then backup "$dst"; fi
	mkdir -p "$(dirname "$dst")"
	cp -p "$src" "$dst"
	echo "  + ${dst#"$DEST"/}"
}

link_instructions() {
	local link="$1"
	if [ "$(readlink "$link" || true)" = "$SHARED" ]; then return; fi
	if [ -f "$link" ] && ! cmp -s "$link" "$SHARED"; then backup "$link"; fi
	mkdir -p "$(dirname "$link")"
	ln -sfn "$SHARED" "$link"
	echo "  + $link → $SHARED"
}

install_generated() {
	local dst="$1" new
	new="$(mktemp)"
	cat >"$new"
	chmod 644 "$new"
	install_file "$new" "$dst"
	rm "$new"
}

# One instruction file and one reviewer for every agent: the Claude Code versions are the source.
install_shared() {
	step "Shared instructions and reviewer (Codex, Antigravity, OpenCode)"
	local reviewer="$DEST/agents/reviewer.md" description body
	install_file "$DEST/CLAUDE.md" "$SHARED"
	link_instructions "$DEST/CLAUDE.md"
	description="$(sed -n 's/^description: //p' "$reviewer")"
	body="$(awk 'n >= 2; /^---$/ { n++ }' "$reviewer" | sed '1{/^$/d;}')"
	if [ -d "$HOME/.codex" ]; then
		link_instructions "$HOME/.codex/AGENTS.md"
		install_generated "$HOME/.codex/agents/reviewer.toml" <<-EOF
			name = "reviewer"
			description = "$description"
			developer_instructions = '''
			$body
			'''
		EOF
	fi
	if [ -d "$HOME/.gemini" ]; then
		link_instructions "$HOME/.gemini/config/AGENTS.md"
		install_generated "$HOME/.gemini/config/agents/reviewer/agent.md" <<-EOF
			---
			name: reviewer
			description: $description
			subagent: true
			mainAgent: false
			tools: [read_file, run_command, manage_task]
			---

			$body
		EOF
	fi
	if [ -d "$HOME/.config/opencode" ]; then link_instructions "$HOME/.config/opencode/AGENTS.md"; fi
}

install_tools() {
	step "CLI tools (Homebrew, npm)"
	brew bundle --file "$REPO/Brewfile"
	npm install --global ccstatusline @playwright/cli @firecrawl/pdf-inspector
	if ! have claude; then
		curl -fsSL https://claude.ai/install.sh | bash
		export PATH="$HOME/.local/bin:$PATH"
	fi
}

# Claude Code downloads by itself any plugin that user settings enable: --config-only keeps this machine's own list.
keep_local_plugins() {
	local rendered="$1" current="$DEST/settings.json" merged
	[ -f "$current" ] || current=/dev/null
	merged="$(jq --slurpfile current "$current" '
		del(.enabledPlugins, .extraKnownMarketplaces)
		+ (($current[0] // {}) | with_entries(select(.key == "enabledPlugins" or .key == "extraKnownMarketplaces")))
	' "$rendered")"
	printf '%s\n' "$merged" >"$rendered"
}

install_config() {
	step "Config → $DEST"
	local file target rendered brew_prefix=/opt/homebrew differing=() answer
	if have brew; then brew_prefix="$(brew --prefix)"; elif [ "$(uname)" != Darwin ]; then brew_prefix="$HOME/.local"; fi
	rendered="$(mktemp)"
	sed -e "s|__CLAUDE_DIR__|$DEST|g" -e "s|__HOME__|$HOME|g" -e "s|__BREW_PREFIX__|$brew_prefix|g" \
		"$SRC/settings.json" >"$rendered"
	if $CONFIG_ONLY; then keep_local_plugins "$rendered"; fi
	chmod 644 "$rendered"

	local pairs=()
	while IFS= read -r file; do
		case "${file#"$SRC"/}" in
		settings.json | plugins.json) continue ;;
		esac
		pairs+=("$file" "$DEST/${file#"$SRC"/}")
	done < <(find "$SRC" -type f ! -name .DS_Store)
	pairs+=("$rendered" "$DEST/settings.json")

	# The repo holds a sanitized copy: on an already configured Mac it is poorer than the local files.
	local i
	for ((i = 0; i < ${#pairs[@]}; i += 2)); do
		target="${pairs[i + 1]}"
		if [ -f "$target" ] && ! cmp -s "${pairs[i]}" "$target"; then differing+=("$target"); fi
	done
	if [ "${#differing[@]}" -gt 0 ] && ! $FORCE; then
		echo "  These files exist and differ (a .bak-$STAMP copy is kept if you continue):"
		printf '    %s\n' "${differing[@]}"
		if [ ! -t 0 ]; then
			rm "$rendered"
			echo "Not a terminal: rerun with --force to replace them." >&2
			exit 1
		fi
		read -r -p "  Replace them? [y/N] " answer
		if [ "$answer" != y ]; then
			rm "$rendered"
			echo "Nothing replaced." >&2
			exit 1
		fi
	fi

	for ((i = 0; i < ${#pairs[@]}; i += 2)); do
		install_file "${pairs[i]}" "${pairs[i + 1]}"
	done
	rm "$rendered"
	# A config dir given by the caller is a test: nothing outside it is touched.
	if [ -z "${CLAUDE_CONFIG_DIR:-}" ]; then install_shared; fi
}

install_gitignore() {
	step "Global gitignore"
	local file line
	file="$(git config --global core.excludesFile || true)"
	if [ -z "$file" ]; then
		file="$HOME/.gitignore_global"
		git config --global core.excludesFile "$file"
	fi
	file="${file/#\~/$HOME}"
	touch "$file"
	for line in '**/.claude/settings.local.json' '.claude/worktrees/' '.claude/plans/'; do
		grep -qxF -- "$line" "$file" || echo "$line" >>"$file"
	done
}

install_plugins() {
	step "Plugin marketplaces and plugins"
	have claude || {
		warn "claude is not in PATH: open a new shell and rerun to install plugins"
		return
	}
	# stdin closed: a confirmation prompt fails the step, with its message shown, instead of hanging unseen.
	local repo plugin out
	while IFS= read -r repo; do
		out="$(claude plugin marketplace add "$repo" </dev/null 2>&1)" || warn "marketplace $repo: $(tail -n 1 <<<"$out")"
	done < <(jq -r '.marketplaces[] | select(.source == "github") | .repo' "$SRC/plugins.json")
	# Which plugins are on or off comes from enabledPlugins in settings.json.
	while IFS= read -r plugin; do
		out="$(claude plugin install "$plugin" --scope user </dev/null 2>&1)" || warn "plugin $plugin: $(tail -n 1 <<<"$out")"
	done < <(jq -r '.plugins[]' "$SRC/plugins.json")
}

if $CONFIG_ONLY; then
	install_config
else
	have brew || {
		echo "Homebrew is missing: install it from https://brew.sh, then rerun." >&2
		exit 1
	}
	install_config
	install_tools
	install_gitignore
	install_plugins
	step "Done. Manual steps are listed in README.md (« Étapes manuelles »)."
fi
