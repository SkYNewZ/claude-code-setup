---
paths:
  - "**/*.{ts,tsx}"
---

# TypeScript / React / Next.js (App Router)

Conventions générales réutilisables. Les conventions d'un projet (architecture, design
system, stratégie de fetching) **priment** si elles divergent.

## TypeScript

- `strict: true` (+ `noUncheckedIndexedAccess`). Jamais de `any` — préférer `unknown` puis narrowing.
- Valider les frontières (réseau, formulaires, `env`) avec un schéma (`zod`) ; ne jamais faire confiance à un cast.
- `satisfies` pour typer sans élargir ; types dérivés (`z.infer`, `Awaited<…>`, `ReturnType<…>`) plutôt que dupliqués.
- Pas d'`enum` TS : union de littéraux (`type X = 'a' | 'b'`) ou objet `as const`.

## React

- Pas de `useEffect` pour de l'état dérivable (calculer au rendu) ni pour synchroniser props → state.
- `key` stable et signifiante (jamais l'index sur une liste mutable).
- Composants petits et composables ; logique réutilisable extraite en hooks (`useX`).

## Next.js App Router

- **Server Components par défaut.** `"use client"` uniquement pour l'interactivité, le state,
  les effets ou les API navigateur — le poser **le plus bas possible** dans l'arbre.
- **Data fetching** : `fetch` dans les Server Components (mémoïsé par requête). Cache **explicite** :
  `force-cache` (statique) · `no-store` (dynamique) · `next: { revalidate: N }`. Éviter les waterfalls —
  paralléliser, streamer avec `<Suspense>`, fichier `loading.tsx`.
- **Mutations** : Server Actions (`"use server"`) + `revalidatePath`/`revalidateTag` ; valider l'entrée (zod) dans l'action.
- **Conventions de fichiers** : `layout` · `page` · `loading` · `error` (Client Component) · `not-found` · `route.ts`.
  Métadonnées via l'API `metadata`/`generateMetadata` — jamais de `<head>` manuel.
- **Secrets** : jamais dans un Client Component ni un bundle ; `NEXT_PUBLIC_*` = public assumé.

## Outils

- Typecheck : `tsc --noEmit` (`-b` en monorepo) · deps circulaires : `madge --circular` · code mort : `knip` · duplication : `jscpd`.
- Toute question d'API React/lib passe par **context7** (cf. `context7.md`), jamais de mémoire ; pour Next.js, les docs locales du projet priment quand il en déclare.
