# claude-code-setup

Ma configuration [Claude Code](https://code.claude.com) : instructions globales, règles, agents, hooks,
verrous de permissions, et un script pour retrouver le même environnement sur un Mac neuf.

Aucun secret n'est versionné. macOS et Homebrew uniquement.

## Installer sur un Mac neuf

1. Installer [Homebrew](https://brew.sh).
2. Cloner et lancer le script :

```bash
git clone https://github.com/SkYNewZ/claude-code-setup.git ~/src/claude-code-setup
```

```bash
cd ~/src/claude-code-setup && ./setup.sh
```

3. Faire les [étapes manuelles](#étapes-manuelles).

Un fichier déjà identique n'est pas touché. Si des fichiers existent et diffèrent, le script les liste et
demande avant de les remplacer (`--force` pour ne pas demander) ; chacun est sauvegardé en `.bak-<date>`.
`./setup.sh --config-only` ne copie que la configuration.

Sur le Mac d'origine, ce script est une restauration, pas une mise à jour : la copie du dépôt est nettoyée,
donc plus pauvre que les fichiers locaux (registre raccourci, identifiants masqués, hooks locaux absents).

## Ce que le script installe

| Quoi | Détail |
|---|---|
| Outils | `Brewfile` : ripgrep, fd, jq, yq, gh, glab, hyperfine, shellcheck, gitleaks, uv, node, bun, gnu-sed, Skills Manager. Par npm : ccstatusline, playwright-cli, pdf-inspector. Claude Code s'il manque. |
| Configuration | Le dossier [`claude/`](claude) copié dans `~/.claude` (tableau ci-dessous). |
| Git | `.claude/plans/`, `.claude/worktrees/` et `**/.claude/settings.local.json` ajoutés au gitignore global. |
| Plugins | Les marketplaces et plugins de [`claude/plugins.json`](claude/plugins.json). Activés ou non selon `enabledPlugins` de `settings.json`. |
| MCP | Context7, avec la clé lue dans la variable `CONTEXT7_API_KEY` si elle existe. |

## Contenu de `claude/`

| Fichier | Rôle |
|---|---|
| [`CLAUDE.md`](claude/CLAUDE.md) | Instructions globales, chargées à chaque session : Git, shell, code, méthode, boucle de vérification. |
| [`rules/`](claude/rules) | Règles. `context7.md` est toujours chargée ; `go`, `ios`, `typescript`, `python`, `rust`, `postgresql`, `ci-github` se chargent selon les fichiers ouverts. |
| [`agents/`](claude/agents) | `implementer` (code une tâche cadrée), `quality-reviewer` (relit un diff), `spec-reviewer` (compare un diff au plan approuvé). |
| [`hooks/`](claude/hooks) | `no-skipci-on-tip.sh` : bloque le push d'un commit `[skip ci]` par l'agent. `zsh-word-split.sh` : bloque une commande qui range plusieurs mots dans une variable puis l'utilise sans guillemets (zsh ne la découpe pas). |
| [`settings.json`](claude/settings.json) | Modèles, mode `auto`, autorisations, verrous, plugins activés. Les chemins de la machine (`__HOME__`, `__CLAUDE_DIR__`, `__BREW_PREFIX__`) sont remplacés à l'installation. |
| [`HARNESS-REGISTER.md`](claude/HARNESS-REGISTER.md) | Registre : pourquoi chaque règle, verrou et hook existe, et quand le revoir. |
| [`commands/`](claude/commands), [`scripts/`](claude/scripts), [`mods/`](claude/mods) | Commande `/perf-audit`, mise à jour des plugins, un mod d'interface (rythme du quota hebdomadaire). |

## Le skill `/bootstrap`

[`templates/skills/bootstrap/`](templates/skills/bootstrap) équipe un projet pour travailler avec Claude Code, ou
l'audite s'il est déjà équipé. Il s'installe comme un skill personnel (Skills Manager, ou une copie dans
`~/.claude/skills/bootstrap/`).

| Commande | Effet |
|---|---|
| `/bootstrap` | Interview, puis pose du harnais : `make verify`, mutation testing avec seuil, hook de format, `CLAUDE.md` court, CI. Sur un projet déjà équipé, commence par l'audit. |
| `/bootstrap audit` | Liste les écarts : `OBSOLETE`, `DUPLICATE` (doublon avec la configuration globale), `MISSING`. Ne modifie rien. |
| `/bootstrap detect`, `inventory`, `apply`, `selftest` | Les sous-commandes du script [`bootstrap.sh`](templates/skills/bootstrap/scripts/bootstrap.sh), utilisables seules. |

Stacks : Go (gremlins), TypeScript (StrykerJS), Rust (cargo-mutants), Python avec uv (mutmut). Il ne recopie rien de ce que `claude/` fournit
déjà, montre le diff avant de remplacer un fichier et ne commite jamais. Tests :
`templates/skills/bootstrap/tests/run.sh`.

## La méthode

### Trois chemins selon le risque

| Chemin | Quand | Ce que fait l'agent |
|---|---|---|
| 1. Borné | 3 fichiers ou moins, résultat clair | Exécute directement. |
| 2. Fonctionnalité claire | Le besoin tient en quelques lignes | Écrit but, contraintes et critère d'acceptation dans le chat, exécute, une passe de relecture. |
| 3. Risqué | Architecture, argent, capacité, migration | Courte spec validée, mode plan, exécution, relecture indépendante. |

### La boucle Definition of Done

Tout plan se termine par une section `## Definition of Done` : au moins trois lignes de la forme
`commande` → résultat attendu. Une fois le plan approuvé et le code écrit, l'agent ne peut pas conclure
sur son propre jugement : il exécute chaque commande, puis deux relecteurs indépendants passent.

![Boucle Definition of Done](docs/dod-loop.svg)

- Les plans vivent dans `./.claude/plans/` du projet, jamais commités (gitignore global).
- `spec-reviewer` reçoit le chemin du plan et le diff de la branche. Il ne rapporte que les écarts dont il
  est sûr à 80 % ou plus.
- `/code-review high` cherche les bugs. Seuls les findings `important` et `CONFIRMED` sont à corriger.
- Un projet peut se dispenser de la règle avec un fichier `.claude/no-dod`.

### Les verrous

Claude Code tourne en mode `auto`. Ces actions demandent quand même un clic, par des règles
`permissions.ask` (109 au total) :

| Verrou | Exemples |
|---|---|
| Merge | `gh pr merge`, `glab mr merge`, merge par API ou MCP, auto-merge |
| Git destructeur | `git reset --hard`, `git clean`, push forcé |
| Release | push d'un tag `vX.Y.Z`, `--tags`, `gh release create` |
| Infra | `kubectl delete`, `helm uninstall`, `terraform apply`, `docker volume rm`, `docker system prune` |
| Mail | envoi par Gmail ou Resend |
| Paiement | écriture par l'API Stripe |
| Déploiement | toute écriture Dokploy (déployer, modifier, supprimer, arrêter…) |

`terraform destroy` et `tofu destroy` sont interdits. Limites connues : un mail ou un paiement envoyé par
le code d'une application, par `curl` ou par une CLI n'est pas arrêté. Voir le registre.

## Étapes manuelles

Ce que le script ne peut pas faire :

1. `gh auth login` et `glab auth login`.
2. Lancer `claude` et se connecter.
3. Dans l'app desktop : rebrancher les connecteurs (Sentry, Gmail, Stripe…).
4. Clé Context7 : `export CONTEXT7_API_KEY=…` avant `./setup.sh`, ou relancer le script après.
5. Skills : les restaurer depuis leur propre sauvegarde (Skills Manager ou copie dans `~/.claude/skills/`) ; ils ne
   sont pas dans ce dépôt.
6. GNU sed : `claude/CLAUDE.md` suppose que `sed` est GNU sed. Ajouter `$(brew --prefix)/opt/gnu-sed/libexec/gnubin`
   en tête du `PATH` (dans `~/.zshrc`).

## Mettre à jour ce dépôt

La sauvegarde est manuelle. Dans une session Claude Code ouverte sur ce dépôt : `/backup-claude-setup`.
Le skill lance `./sync.sh`, qui prépare l'export dans un dossier temporaire et ne remplace `claude/` que si
tout est propre. Il refuse, dans l'export, les autres fichiers publiés et les messages des commits non poussés :

- un chemin personnel, un terme de `.private-patterns`, un nom de mémoire, un secret (gitleaks) ;
- un nom d'utilisateur, de machine ou de compte, lu sur la machine au lancement (seuls `LICENSE` et l'URL du
  dépôt peuvent le porter) ;
- une adresse du réseau local, un hôte `.local` ou `.lan`, une adresse e-mail ;
- dans `settings.json`, un chemin vers un fichier absent de l'export et non gardé ;
- une règle toujours chargée hors de la liste `ALWAYS_RULES` ;
- une section ou une colonne inconnue du registre. La colonne « Why » n'est jamais publiée.

Les mods, hooks, plugins et marketplaces dont le nom contient un terme de `.private-patterns` sont retirés
de l'export. `./sync.sh --check` fait tous les contrôles sans toucher à `claude/`.

`sync.sh` lit ses termes privés dans `.private-patterns`, un fichier local jamais commité (une expression
régulière par ligne). Sans ce fichier, l'export est refusé.

## Ce qui n'est pas ici

`~/.claude.json` (clés), `settings.local.json`, les mémoires, l'historique des sessions, les tâches
planifiées, les skills (dépôt à part), les agents `impeccable-*` (réinstallés par leur skill), la règle et le
diagnostic Little Snitch (ils supposent ce pare-feu) et les mods ou hooks d'appareils locaux.

## Licence

[MIT](LICENSE)
