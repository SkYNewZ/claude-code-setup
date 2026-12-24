---
paths: ["**/*.{py,pyi}", "**/pyproject.toml"]
---

Defaults for a new project; an existing one decides for itself.

- `uv` for everything; a lone script carries its dependencies (`uv add --script`).
- Checks: `uv run ruff format --check && uv run ruff check && uv run ty check && uv run pytest`. A silenced alert carries its code and its reason.
- Real databases through `testcontainers`, not mocks.
