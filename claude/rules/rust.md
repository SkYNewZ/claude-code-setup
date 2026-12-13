---
paths:
  - "**/*.rs"
---

# Rust (édition 2024)

Défauts pour un projet neuf. Un projet existant impose les siens : `Cargo.toml` (`edition`, `rust-version`, `[lints]`), `rustfmt.toml`, `clippy.toml`, `deny.toml`, CLAUDE.md ou rule projet.

## Outillage

- `cargo new` (édition 2024). Toolchain stable ; vérifier la dernière version stable d'un outil ou d'une crate avant de l'épingler. `Cargo.lock` commité.
- `rust-version` (MSRV) déclarée dans `Cargo.toml` ; Clippy la lit pour ses suggestions.
- Workspace : `resolver = "3"` explicite dans un manifest virtuel ; versions dans `[workspace.dependencies]` (`dep.workspace = true` côté membre), lints dans `[workspace.lints]` (`[lints] workspace = true` côté membre).
- `cargo fmt` sans config sauf besoin (4 espaces, largeur 100, style guide officiel).
- `cargo-deny` (`deny.toml` via `cargo deny init`) : advisories RustSec, licences, doublons, sources. `cargo machete` : dépendances inutilisées ; faux positif → `[package.metadata.cargo-machete] ignored = [...]`.
- Gate : `cargo fmt --check && cargo clippy --all-targets --all-features -- -D warnings && cargo test --all-features && cargo deny check && cargo machete`.

## Lints

Dans `Cargo.toml` (ou `[workspace.lints]`) — un groupe prend `priority = -1` pour que les lints individuels le surchargent :

```toml
[lints.rust]
unsafe_code = "forbid"          # retirer seulement si unsafe est requis, puis `deny` + SAFETY

[lints.clippy]
pedantic = { level = "warn", priority = -1 }
module_name_repetitions = "allow"
must_use_candidate = "allow"
unwrap_used = "warn"
expect_used = "warn"
dbg_macro = "warn"
todo = "warn"
print_stdout = "warn"           # lib et backend ; `allow` dans une CLI
allow_attributes_without_reason = "warn"
undocumented_unsafe_blocks = "warn"
```

`clippy.toml` : `allow-unwrap-in-tests = true`, `allow-expect-in-tests = true` (sinon `--all-targets -D warnings` échoue sur les tests).
Une alerte se corrige. Exception : `#[expect(clippy::lint, reason = "...")]`, jamais `#[allow]` nu (`expect` signale quand l'exception devient inutile).

## Erreurs et panics

- Fonction faillible → `Result`. `panic!` réservé aux invariants violés (bug), jamais aux entrées externes.
- Pas de `unwrap()` hors tests ; `expect("pourquoi c'est impossible")` quand l'invariant est prouvé localement. Pas de `todo!`/`unimplemented!` livré.
- Lib et modules : `enum` d'erreur typée `thiserror` (`#[error(...)]`, `#[from]`), une par domaine, jamais `anyhow` dans une API publique.
- Binaire : `anyhow::Result` + `.context("…")` / `.with_context(|| …)` à chaque frontière d'E/S ; `main() -> anyhow::Result<()>`.
- `?` pour propager ; pas de `match` qui ne fait que re-wrapper. Jamais `let _ = résultat_faillible;` sans raison écrite.

## Types et API (Rust API Guidelines)

- Nommage RFC 430 : `UpperCamelCase` types/traits, `snake_case` fonctions/modules, `SCREAMING_SNAKE_CASE` constantes ; sigles comme un mot (`HttpClient`, `Uuid`).
- Conversions : `as_` (emprunt, gratuit), `to_` (coûteux), `into_` (consomme) ; getters sans `get_` (`fn name(&self)`) ; `iter`/`iter_mut`/`into_iter`.
- Traits `From`/`TryFrom`/`AsRef` plutôt que méthodes ad hoc. Dériver `Debug` sur tout type public, plus `Clone`, `PartialEq`, `Eq`, `Hash`, `Default` quand ils ont un sens.
- Champs privés + constructeur `new`/`try_new` qui valide ; builder si beaucoup d'options.
- Newtype et `enum` plutôt que `bool`, `String` ou `Option` porteurs de sens (`Status::Active`, pas `"active"`). Valeur sérialisée (`serde(rename_all)`) = contrat wire/stockage, ne change pas au refactor.
- Paramètres empruntés (`&str`, `&[T]`, `impl AsRef<Path>`) ; retour possédé. Cloner seulement quand l'emprunt ne passe pas, pas pour faire taire le borrow checker.
- Pas de `pub` par défaut : `pub(crate)` suffit hors API.

## Unsafe

- Interdit par défaut (`unsafe_code = "forbid"`). Si requis : bloc minimal, `// SAFETY: <invariant tenu>` au-dessus de chaque bloc, `# Safety` dans la doc de chaque `unsafe fn` publique.
- Édition 2024 : `unsafe extern "C" { … }`, `#[unsafe(no_mangle)]`, `std::env::set_var`/`remove_var` sont `unsafe` (lire la config, ne pas muter l'env), opérations dans une `unsafe fn` encore dans un bloc `unsafe {}`.

## Édition 2024

- `if let … && let …` (let chains) plutôt que des `if let` imbriqués.
- `gen` est réservé (`r#gen` pour un identifiant existant).
- RPIT capture toutes les lifetimes en portée : restreindre avec `use<..>`.
- Migration d'édition : `cargo fix --edition`, jamais à la main.

## Docs

- Règle globale (pas de docstrings) appliquée aux binaires et au code interne.
- Lib publiée : `///` sur l'API publique, sections `# Errors`, `# Panics`, `# Safety` ; exemples avec `?`, pas `unwrap` ; activer `missing_docs` côté projet.

## Async (tokio)

- Aucun appel bloquant dans une `async fn` : `tokio::task::spawn_blocking` ou API async. Pas de `std::sync::Mutex` tenu à travers un `.await`.
- Tâches structurées (`JoinSet`, annulation via `CancellationToken` / `select!`) ; jamais de `spawn` sans propriétaire ni arrêt.
- Logs : `tracing` (`#[instrument]`, champs structurés) ; une lib n'installe aucun subscriber, l'application le fait.

## Tests

- Unitaires dans `#[cfg(test)] mod tests` du même fichier ; intégration dans `tests/`. Tests retournant `Result` pour utiliser `?`.
- Infra réelle via `testcontainers` plutôt que mocks DB / Redis ; traits pour isoler les dépendances externes seulement à la frontière.
