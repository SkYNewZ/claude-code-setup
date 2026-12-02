fmt:
	uv run ruff format
check:
	uv run ruff format --check
	uv run ruff check
	uv run ty check
test:
	uv run pytest --ignore=mutants
build:
	@if grep -q '^\[build-system\]' pyproject.toml; then uv build -q; else uv sync --locked; fi
