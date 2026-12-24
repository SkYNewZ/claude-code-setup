# pstack model configuration. One line per role. Delete a line to fall back to the skill default.
# `inherit-parent` or `auto` as a value: the role runs on the parent chat model (omit the subagent `model` and spawn a general-purpose subagent). Alias entries in a panel list still count toward its fan-out.
# A value `<model> <effort>`, such as `opus high`, is the subagent tool's model and effort. Pass both on every spawn.
# A `gpt-*` value is not an Agent model. Run it with Bash, prompt on stdin: `codex exec -m <model> -c model_reasoning_effort=<effort> -s read-only --skip-git-repo-check -`
# defaults: 3
# budget: medium (high)
feature, refactoring: opus high
bug-fix: opus high
perf-issue: opus high
hillclimb: opus high
judgment and prose: opus high
arena runners: fable medium, opus medium, inherit-parent
arena cross-judge pool: gpt-6.3-astra medium
swarm workers: opus medium
interrogate reviewers: fable medium, opus medium, inherit-parent
