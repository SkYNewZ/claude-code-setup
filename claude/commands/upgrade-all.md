---
description: Met à jour tous les plugins (/plugin-updates --upgrade) puis toute la bibliothèque de skills (/manage-skills)
allowed-tools: Bash(~/.claude/scripts/plugin-updates.sh:*), Skill(manage-skills)
disable-model-invocation: true
---

1. Exécute `~/.claude/scripts/plugin-updates.sh --upgrade` (timeout 600000 ms). C'est `/plugin-updates --upgrade`, que l'outil Skill ne peut pas appeler.
2. Même si l'étape 1 échoue, appelle le skill `manage-skills` et suis son workflow « Update everything » : `skills check --all`, puis `skills update --all`, en `--json`. Jamais `--force`.

Trois skills sont custom, écrits à la main, sans source distante : `brew`, `compact-chat-handoff`, `bambuddy`. Leur échec de mise à jour (`source_missing`, « Original source path no longer exists ») est normal : ne le compte pas comme un échec, ne propose ni `set-source` ni suppression. Tout autre skill en échec reste à signaler.

Termine par un seul résumé court :
- plugins et skills mis à jour ;
- échecs et comparaisons impossibles ;
- skills retenus (`held_back_removals`, avec les chemins) ou dont la source a disparu (`source_gone`) : demande quoi en faire, ne supprime rien ;
- redémarrage de Claude Code requis si un plugin a été mis à jour.
