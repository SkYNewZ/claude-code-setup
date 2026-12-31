# claude-code-setup

Ma configuration [Claude Code](https://code.claude.com) : instructions globales, règles, agents, hooks,
verrous de permissions. Un script retrouve le même environnement sur un Mac neuf, un autre garde une machine
Linux à jour. Codex, Antigravity et OpenCode partagent les mêmes instructions.

Aucun secret n'est versionné. L'installation complète demande macOS et Homebrew ; la configuration seule
s'installe aussi sous Linux.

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
Les instructions et le relecteur des autres agents sont remplacés sans question, avec la même sauvegarde.
`./setup.sh --config-only` n'installe que la configuration, sans changer les plugins activés.

Sur le Mac d'origine, ce script est une restauration, pas une mise à jour : la copie du dépôt est nettoyée,
donc plus pauvre que les fichiers locaux (registre raccourci, identifiants masqués, hooks locaux absents).

## Garder une autre machine à jour

[`pull.sh`](pull.sh) suit `origin/main` sans jamais pousser. À chaque nouveau commit, il applique `claude/` :
le dépôt gagne, et un fichier local différent est d'abord sauvegardé en `.bak-<date>`. Un fichier retiré du
dépôt est renommé de la même façon. Aucun plugin ni outil n'est installé : la machine garde sa propre liste de
plugins activés.

[`pull-skills.sh`](pull-skills.sh) passe ensuite : il récupère la bibliothèque Skills Manager, déploie les presets
listés en tête du script sur Claude Code, Codex et Antigravity, et retire les skills sortis de ces presets. Un skill
déployé à la main reste en place. Il faut `skills-manager-cli` et une bibliothèque déjà restaurée
(`skills-manager-cli git clone <url>`).

Un skill trop gros pour cette sauvegarde (100 Mo) va dans `EXTERNAL`, en tête du script : il est installé, mis à jour et
déployé chaque jour depuis son propre dépôt.

Sous Linux avec systemd (WSL compris), une fois par jour et deux minutes après le démarrage :

```bash
git clone https://github.com/SkYNewZ/claude-code-setup.git ~/src/claude-code-setup
systemctl --user enable --now ~/src/claude-code-setup/systemd/claude-code-setup.{service,timer}
```

| Besoin | Commande |
|---|---|
| Synchroniser tout de suite | `~/src/claude-code-setup/pull.sh` |
| Synchroniser les skills tout de suite | `~/src/claude-code-setup/pull-skills.sh` |
| Voir le dernier passage | `journalctl --user -u claude-code-setup -n 20` |

## Ce que le script installe

| Quoi | Détail |
|---|---|
| Outils | `Brewfile` : ripgrep, fd, jq, yq, gh, glab, hyperfine, shellcheck, gitleaks, uv, node, bun, gnu-sed, Skills Manager. Par npm : ccstatusline, playwright-cli, pdf-inspector. Claude Code s'il manque. |
| Configuration | Le dossier [`claude/`](claude) copié dans `~/.claude` (tableau ci-dessous). |
| Autres agents | Le texte de `CLAUDE.md` est placé dans `~/.agents/AGENTS.md`, et Claude Code, Codex, Antigravity et OpenCode le lisent par un lien. Codex et Antigravity reçoivent aussi l'agent `reviewer`. Un outil dont le dossier n'existe pas est ignoré. |
| Git | `.claude/plans/`, `.claude/worktrees/` et `**/.claude/settings.local.json` ajoutés au gitignore global. |
| Plugins | Les marketplaces et plugins de [`claude/plugins.json`](claude/plugins.json). Activés ou non selon `enabledPlugins` de `settings.json`. |

## Contenu de `claude/`

| Fichier | Rôle |
|---|---|
| [`CLAUDE.md`](claude/CLAUDE.md) | Instructions globales, chargées à chaque session : réponses, méthode, autres agents, conventions. |
| [`rules/`](claude/rules) | Règles. `pstack-models.md` (modèles du skill pstack) est toujours chargée ; `go`, `ios`, `typescript`, `python`, `rust`, `ci-github` se chargent selon les fichiers ouverts. |
| [`agents/`](claude/agents) | `reviewer` : relit un diff sensible, et le compare au plan s'il y en a un. |
| [`hooks/`](claude/hooks) | `no-skipci-on-tip.sh` : bloque le push d'un commit `[skip ci]` par l'agent. `zsh-word-split.sh` : bloque une commande qui range plusieurs mots dans une variable puis l'utilise sans guillemets (zsh ne la découpe pas). |
| [`settings.json`](claude/settings.json) | Modèles, mode `auto`, autorisations, verrous, plugins activés. Les chemins de la machine (`__HOME__`, `__CLAUDE_DIR__`, `__BREW_PREFIX__`) sont remplacés à l'installation. |
| [`HARNESS-REGISTER.md`](claude/HARNESS-REGISTER.md) | Registre : pourquoi chaque règle, verrou et hook existe, et quand le revoir. |
| [`commands/`](claude/commands), [`scripts/`](claude/scripts), [`mods/`](claude/mods) | Commandes `/perf-audit` et `/upgrade-all`, mise à jour des plugins, deux mods d'interface (rythme du quota hebdomadaire, décors jour et nuit). |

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

| Moment | Ce que fait l'agent |
|---|---|
| Avant | Pour l'architecture, une nouvelle fonctionnalité ou une migration sur un sujet sensible (argent, données personnelles, santé) : une courte spec validée. Pour tout travail non trivial : il nomme la commande qui prouvera le résultat. |
| Pendant | La solution la plus simple qui marche. Les tests de ce qui change, une fois. |
| Avant un merge | Le `/quality-gate` du projet, sinon `/simplify` puis une relecture. Une seconde relecture ne suit qu'un correctif grave. |

### Les verrous

Claude Code tourne en mode `auto`. Ces actions demandent quand même un clic, par des règles
`permissions.ask` (120 règles distinctes) :

| Verrou | Exemples |
|---|---|
| Merge | `gh pr merge`, `glab mr merge`, merge par API ou MCP, auto-merge |
| Git destructeur | `git reset --hard`, `git clean`, push forcé |
| Release | push avec `--tags` ou `refs/tags/…`, `gh release create` |
| Infra | `kubectl delete`, `helm uninstall`, `terraform apply`, `docker volume prune`, `docker system prune` |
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
4. Serveurs MCP (Context7…) : les ajouter dans T3 Code. Aucun n'est global dans Claude Code.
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
planifiées, les skills (dépôt à part), les agents `impeccable-*` (réinstallés par leur skill), le
diagnostic Little Snitch (il suppose ce pare-feu), la liste des connecteurs refusés et les mods ou hooks d'appareils locaux.

## Licence

[MIT](LICENSE)
