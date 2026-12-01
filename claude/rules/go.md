---
paths:
  - "**/*.go"
---

# Go

- Layout : `cmd/` (points d'entrée), `internal/` (tout le reste) — pas de `pkg/`
- Lint : `golangci-lint` dernière version stable (config v2, `default: all` avec disable list projet, cf. `.golangci.yaml`) ; forbidigo interdit `fmt.Print*` et `panic`
- Tooling : toujours la dernière version stable/LTS (Go, golangci-lint, mockery, Atlas…) — vérifier avant d'épingler une version
- Logging : `log/slog` uniquement
- Tests : `testify/assert` + `testify/mock` ; mocks générés par `mockery` (`.mockery.yaml`) ; infra réelle via `testcontainers-go` — pas de mocks DB/Redis
- Génération : `go generate ./...` — tools déclarés par la directive `tool` de `go.mod` (`go get -tool`)
- Build : `Makefile`
- Release : `goreleaser` (binaires), `ko` (images OCI)
- Style : [Google Go Style Guide](https://google.github.io/styleguide/go/best-practices)

## Idiomes

- **Erreurs** : toujours gérer, jamais `_ = err`. Envelopper avec `fmt.Errorf("contexte: %w", err)` ;
  vérifier avec `errors.Is`/`errors.As` ; types d'erreur dédiés pour les cas structurés.
- **Interfaces** : accepter des interfaces, retourner des types concrets ; définir l'interface côté
  **appelant**, pas côté implémentation ; préférer les interfaces à une seule méthode (suffixe `-er`).
- **Concurrence** : `context.Context` en **premier paramètre** des fonctions bloquantes, `defer cancel()`
  après création ; `WaitGroup` pour les groupes de goroutines ; canaux pour communiquer, mutex pour
  protéger un état. Jamais de goroutine sans condition de terminaison.
- **Nommage** : court pour les variables courtes (`i`, `n`, `err`, `ok`) ; pas de bégaiement
  (`user.ID`, pas `user.UserID`) ; sigles en casse constante (`userID`, `httpClient`).
- **Interdits** : pas de `_` pour ignorer une erreur, pas de logique métier dans `init()`, pas d'état
  global mutable, pas d'`interface{}`/`any` là où les génériques conviennent.

## Enums

- **Aucune string littérale arbitraire comme valeur énumérée** : tout ensemble fermé
  de valeurs (status, visibility, level, kind…) est un type nommé `type X string` +
  bloc `const` de valeurs typées. Pas de littéral épars en comparaison, assignation,
  `switch/case` ni de `map[string]bool` ad hoc dupliquée.
- La valeur sérialisée est un contrat : elle doit rester identique au wire (JSON) et
  au stockage (CHECK SQL / colonne sqlc) — un refactor enum ne change jamais la chaîne.
- sqlc type ces colonnes en `string` brut : convertir **uniquement à la frontière DB**
  (`X(row.Status)` à la lecture, `string(x)` au paramètre), le domaine manipule le type.
- Regrouper les définitions par module dans un `enums.go` (méthode `Valid()` /
  helper `ValidX(string) bool` pour valider l'entrée non typée).
- Enum partagé entre modules : le définir dans le module propriétaire de l'attribut,
  les autres l'importent — jamais de copie.
