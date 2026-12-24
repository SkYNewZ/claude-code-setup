---
paths: ["**/*.rs"]
---

Defaults for a new project; an existing one decides for itself.

- Checks: `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings`, `cargo test`, `cargo deny check`, `cargo machete`.
- `unsafe_code = "forbid"`. A lint is fixed, or silenced with `#[expect(..., reason = "...")]`, never `#[allow]`.
- No `unwrap()` outside tests. `thiserror` in modules, `anyhow` with context in the binary.
- Real databases through `testcontainers`, not mocks.
