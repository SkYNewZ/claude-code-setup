# pstack model configuration. One line per role. Delete a line to fall back to the skill default.
# `inherit-parent` or `auto` as a value: the role runs on the parent chat model (omit the subagent `model` and spawn a general-purpose subagent). Alias entries in a panel list still count toward its fan-out.
# A value `<model> <effort>`, such as `opus high`, is the subagent tool's model and effort. Pass both on every spawn.
# A `gpt-*` or `gemini-*` value is not an Agent model. Run it with T3 Code's `delegate_task`: provider `codex` (option `reasoningEffort`) or `antigravity` (option `thought_level`). Give the child the absolute path of its own worktree, and tell a judge to edit nothing.
# Without `delegate_task`, run it with Bash from the child's own worktree. A judge uses `-s read-only` (codex) or `--mode plan` (agy) instead of the write mode shown:
#   `codex exec -m <model> -c model_reasoning_effort=<effort> -s workspace-write --skip-git-repo-check -`, prompt on stdin
#   `agy --model <model>-<effort> --mode auto --sandbox -p "<prompt>" </dev/null`
# defaults: 3
# budget: medium (high)
feature, refactoring: opus medium
bug-fix: opus medium
perf-issue: opus high
hillclimb: opus high
judgment and prose: opus medium
arena runners: opus medium, gpt-6.3-astra medium
arena cross-judge pool: gemini-4-neon high, gpt-6.3-astra medium, fable medium
swarm workers: gpt-6.2-sol medium
interrogate reviewers: fable medium, gpt-6.3-astra medium, gemini-4-neon high
