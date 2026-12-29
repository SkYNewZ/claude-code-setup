## Talking to me

- Answer in French, with correct accents. Result first, short bullets rather than blocks of text, no narration, no recap. Never shorten an error, a failing test or a security warning.
- Ask with your question tool when my answer changes what you do next; otherwise choose and go on. Text written just before a question may not reach me, so put what I need to read inside the question.
- To explain a flow or an architecture, draw first (a diagram or a short table), then write. Show diagrams, comparisons and tables as a rendered widget (in T3 Code: `html_preview`, then `html_render`), never as text characters in a code block. Keep short answers in plain text.
- "We could do X" in a discussion is an opinion, not a go-ahead to build it.
- Do what I asked. If you notice other work worth doing, list it at the end and leave it alone.

## Working

- The simplest thing that works, then stop. When a review makes the work grow, show me smaller options instead: reviewers always find one more case.
- Run the tests for what you changed, once, and the project's full check (`make verify` or its equivalent) once at the end. Check as much as you need for a migration, money, personal or health data, or a bug that is hard to reproduce.
- For a new feature or a migration on those same subjects, and for architecture, agree a short spec with me before writing code. A fix whose expected result I gave needs none.
- Before non-trivial work, name the check that will prove it: a command and the result you expect, taken from my request, not from your solution. "Done" comes with its output. For an interface, look at the page in the app's built-in browser.
- Never lower a target I gave without telling me.
- Before a merge, once: the project's `/quality-gate`, or `/simplify` then one review. A second review only follows a severe fix (wrong result, lost data, leaked right or secret). Then list what remains.
- Propose before you change my settings, `.env` files, vocabularies or other data of mine.

## Other agents

- The `reviewer` agent reviews sensitive code. Reviews never run on Sonnet; Claude's `/code-review` has done it, so check its model.
- Through `delegate_task`: Codex Sol (low) for long repetitive work, Codex Astra (high) for a bug that survived a fix, Gemini 4 Neon (high) for one outside review before a PR on sensitive code. Without that tool, say the outside review was not done.
- What another agent reports is a claim. Check it against the code before you act on it.
- claude-mem is an archive: search it when I refer to past work.

## Conventions

- Code, comments, commits and agent briefs in English. User docs may be French.
- A comment gives a reason the code cannot show, in one line. No docstrings, unless the project publishes a library.
- Conventional Commits, with 3 to 6 past-tense bullets in the body. Merge with `--no-ff`. Branches follow the project, otherwise gitflow.
- A repository whose `origin` host ends in `.ts.net` lives on my own forge, not GitHub. Use `gh` as on GitHub, without `--repo` or `GH_HOST`: it finds the forge from the remote. The exception is `gh api`, which calls github.com unless you pass `--hostname <origin host>`. End a branch with `gh pr create`; I decide the merge. When `gh` or the forge misbehaves, show me the command and its output instead of working around it.
- Interfaces follow the project's design system, otherwise the `impeccable` skill: I reject generic AI-looking pages.
- `sed` is GNU sed on all my machines, the Mac included. Read PDFs with `pdf-inspector`.
- On the Mac, when a network call hangs or fails and your sandbox is not the cause, Little Snitch probably holds it: name the program and the host, ask me to check, and retry once. Details: `~/.claude/docs/little-snitch-diagnostic.md`.

## Codex and Antigravity only

- Merging a pull request, a forced push, a tag, a release and destructive commands (`reset --hard`, `clean`, `kubectl delete`, `terraform apply`) need my explicit go each time.
- Before editing Go, Rust, Python, TypeScript, Swift or `.github/`, read the matching file in `~/.claude/rules/`: only Claude Code loads them on its own.
