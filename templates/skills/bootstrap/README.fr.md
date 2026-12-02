# bootstrap

[English version](README.md)

Un skill Claude Code qui prépare un dépôt au travail avec un agent de code, ou qui audite un dépôt déjà préparé.
Il n'écrit aucun code de fonctionnalité. Il installe les contrôles que tout changement devra ensuite passer, d'où le
nom de méta-skill que je lui donne.

![Fonctionnement de /bootstrap](docs/flow.svg)

## Ce qu'il fait

Lance `/bootstrap` dans un dépôt Go, TypeScript, Rust ou Python (uv). Le skill lit le projet, lit ta configuration globale de
Claude Code dans `~/.claude`, pose quelques questions, puis écrit ces fichiers :

| Fichier | Ce qu'il apporte |
|---|---|
| `Makefile` | `make verify`, la commande unique qui enchaîne contrôle du format, lint, typage, tests, mutation testing et build |
| `scripts/mutate.sh` | Mutation testing sur ce qui a changé depuis la branche de base, avec un score qui échoue sous 80 % |
| `.claude/hooks/format.sh` | Formate chaque fichier que l'agent modifie. Il ne bloque jamais et reste silencieux |
| `.claude/settings.json` | Branche les hooks. Aucune permission ni interdiction n'est ajoutée |
| `CLAUDE.md` | Les commandes ci-dessus, puis une courte section d'architecture. Moins de 60 lignes |
| `.github/workflows/verify.yml` | Lance `make verify` sur les pull requests et la mutation complète sur la branche principale |
| `.gitignore` | Le modèle officiel de la stack, pris dans [github/gitignore](https://github.com/github/gitignore) |

Trois autres sont optionnels : un hook Stop qui lance `make check` en fin de tour, un agent relecteur en lecture seule
pour les zones que tu désignes comme sensibles, et des rules ciblées par chemin pour les faits que le code ne montre pas.

## Pourquoi le mutation testing

Une suite de tests peut passer sans rien vérifier. Le mutation testing modifie le code exprès (`>=` devient `>`, une
fonction renvoie `true`) et relance les tests. Une modification qu'aucun test ne remarque est un mutant survivant.
`make mutate` affiche chacun sous la forme `survivor fichier:ligne` et échoue quand moins de 80 % sont détectés. Un
agent ne peut donc pas déclarer une tâche finie avec des tests qui n'affirment rien.

Les outils sont gremlins pour Go, StrykerJS pour TypeScript, cargo-mutants pour Rust et mutmut pour Python.

## Il lit d'abord ta configuration globale

Avant d'écrire quoi que ce soit, `bootstrap.sh inventory` liste ce que `~/.claude` fournit déjà : rules, agents,
hooks, commandes autorisées. Rien de cela n'est recopié dans le projet. Un agent relecteur dont le nom masquerait un
agent global est refusé, et un projet qui formate déjà ses fichiers avec son propre hook le garde comme seul hook de
format.

## Commandes

| Commande | Effet |
|---|---|
| `/bootstrap` | Toute la procédure. Sur un projet équipé, elle commence par l'audit |
| `/bootstrap audit [dossier]` | Liste les écarts et ne modifie rien |
| `/bootstrap detect [dossier]` | Affiche en JSON de quoi le projet est fait |
| `/bootstrap inventory` | Affiche en JSON ce que la configuration globale fournit |
| `/bootstrap apply [dossier] --answers fichier.json` | Écrit les fichiers à partir d'un fichier de réponses, sans l'interview |
| `/bootstrap selftest [dossier]` | Envoie un faux payload à chaque hook et vérifie son effet |

Le dossier vaut le dossier courant par défaut. Chaque sous-commande s'appelle aussi directement :
`scripts/bootstrap.sh audit`.

## L'audit

`audit` affiche une ligne par écart, de trois sortes :

- `OBSOLETE` : ce que Claude Code n'accepte plus, par exemple un matcher de hook qui nomme l'outil `MultiEdit`, supprimé.
- `DUPLICATE` : ce que la configuration globale fait déjà, par exemple une permission accordée deux fois ou une
  consigne recopiée du `CLAUDE.md` global.
- `MISSING` : une pièce du harnais absente, par exemple un mutation testing sans seuil bloquant.

Il sort en code 1 tant qu'il reste un écart, ce qui permet de le lancer en CI.

## Ce qu'il ne fait pas

Il ne commite jamais et ne pousse jamais. Un fichier qui existe et diffère est montré sous forme de diff et laissé en
l'état tant que tu ne l'acceptes pas. `Makefile`, `.gitignore` et `CLAUDE.md` reçoivent un bloc balisé ajouté à la
fin, et tes lignes restent où elles sont. Le lancer deux fois ne change rien la seconde fois.

## Installation

```bash
cp -R templates/skills/bootstrap ~/.claude/skills/bootstrap
```

Tape ensuite `/bootstrap` dans une session Claude Code. Il faut `jq`, `git` et `gh`, plus les outils de ta stack ;
`detect` nomme ceux qui manquent avec leur commande d'installation.

## Limites

- Une stack par projet, détectée à la racine du dépôt.
- Un projet TypeScript doit tester avec Vitest, et StrykerJS 10 demande TypeScript 6 : il ne lit pas un tsconfig sous TypeScript 7.
- gremlins ignore les fichiers que git ne suit pas encore. Quand un nouveau fichier Go n'est pas suivi, la mutation couvre tout le module.
- Un projet Python doit utiliser uv (`pyproject.toml` et `uv.lock`), ruff, ty et pytest. mutmut mute les fichiers modifiés en entier, pas seulement les lignes changées.
- Le workflow généré passe `actionlint`. Il n'a pas encore tourné sur GitHub.
- L'interview demande une session interactive. Sans écran, on passe par `--answers`.

## Tests

```bash
tests/run.sh               # tout, environ 20 minutes
tests/run.sh --only hooks  # un seul cas
```

La suite construit des projets jetables en Go, TypeScript, Rust et Python, pose le harnais, y glisse un test faible et vérifie
que `make mutate` échoue dessus. Les cas `skill` et `args` appellent `claude -p` et utilisent ton compte.
