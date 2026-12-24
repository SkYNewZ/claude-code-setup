---
paths: ["**/*.go"]
---

Defaults for a new project; an existing one decides for itself.

- `cmd/` and `internal/`, no `pkg/`. `log/slog` only. Tools through the `tool` directive of `go.mod`.
- Tests: `testify`, mocks by `mockery`, real databases through `testcontainers-go`.
- A closed set of values is a named type with constants and a `Valid()`. sqlc returns plain strings: convert at the database boundary only.
- Releases: `goreleaser` for binaries, `ko` for images. Check the latest stable version of a tool before pinning it.
