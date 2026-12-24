---
paths: ["**/*.{ts,tsx}"]
---

Defaults for a new project; an existing one decides for itself.

- `strict` with `noUncheckedIndexedAccess`. Unions of literals, no `enum`. `zod` at every boundary.
- For Next.js, read the docs bundled in `node_modules/next/dist/docs/` before using an API: it changes at each major version.
