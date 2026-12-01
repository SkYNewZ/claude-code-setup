---
paths:
  - "**/*.sql"
---

# PostgreSQL

Migrations sûres, requêtes paramétrées, indexation maîtrisée. Conventions projet (RLS, multi-tenant,
outil de migration) priment.

## Schéma

- `TIMESTAMPTZ` pour **tout** horodatage (jamais `TIMESTAMP` sans fuseau) — stockage en UTC.
- `UUID` pour les identifiants publics, `BIGSERIAL`/`bigint identity` pour les clés internes.
- `NOT NULL` par défaut — nullable seulement quand c'est un choix explicite.
- Clés étrangères avec `ON DELETE` explicite ; `CHECK` pour les invariants de domaine (y compris la
  validation des valeurs énumérées, contrat partagé avec le code).

## Requêtes

- **Toujours paramétré** — jamais d'interpolation de chaîne (sqlc/pgx le garantissent : rester dans ce cadre).
- `SELECT` de colonnes explicites, jamais `SELECT *`.
- `LIMIT` sur tout résultat potentiellement grand (pagination par curseur côté API).
- `EXPLAIN (ANALYZE, BUFFERS)` avant de livrer une requête complexe.

## Index

- Indexer chaque colonne de clé étrangère et chaque colonne de filtrage tenant.
- `CREATE INDEX CONCURRENTLY` sur les tables en production (non bloquant) — hors transaction.
- Index partiels pour les sous-ensembles fréquemment filtrés ; supprimer les index inutilisés.

## Migrations & transactions

- Migrations versionnées et **non destructives** par défaut (pattern expand → migrate → contract) ;
  ajout de colonne volumineuse = multi-étapes avec backfill. Jamais de changement de schéma au boot.
- `BEGIN`/`COMMIT` explicites pour un changement multi-instructions ; `statement_timeout` pour borner
  les requêtes ; `SELECT … FOR UPDATE` pour le verrouillage de ligne.

## Interdits

- Pas de `SELECT *`, pas de SQL interpolé, pas de `TRUNCATE` depuis le code applicatif.
- Pas de changement de schéma destructif sans annotation explicite, ni en heure de pointe.
