---
paths:
  - "**/*.{py,pyi}"
  - "**/pyproject.toml"
---

# Python 3.12+

Défauts pour un projet neuf. Un projet existant impose les siens : lockfile (`poetry.lock`, `requirements*.txt`), outils, `requires-python` (syntaxe comprise), CLAUDE.md ou rule projet.

## Outillage (Astral)

- `uv` : `uv add` / `uv add --dev` (→ `[dependency-groups]`), `uv run <cmd>`, `uv.lock` commité. Pas de `pip install` dans un projet uv.
- Script autonome : métadonnées PEP 723 via `uv add --script script.py <dep>`, lancé par `uv run script.py`.
- `ruff format` + `ruff check --fix`. Sous `[tool.ruff.lint]` : `select = ["E", "W", "F", "I", "UP", "B", "SIM", "C4", "PTH", "DTZ", "S", "PT", "BLE", "RUF"]`, `ignore = ["E501"]` (le formateur gère la longueur), `per-file-ignores = { "tests/**" = ["S101", "S105", "S106", "S311"] }`. Une alerte ruff se corrige ; un `# noqa: CODE` porte le code et la raison.
- `ty check` : zéro diagnostic. Version lue depuis `requires-python` ; surcharge dans `[tool.ty.environment]`. Suppression : `# ty: ignore[<rule>]` avec raison, jamais nu.
- Gate : `uv run ruff format --check && uv run ruff check && uv run ty check && uv run pytest`.
- Vérifier la dernière version stable d'un outil avant de l'épingler.

## Projet

- Tout dans `pyproject.toml` (PEP 621) : pas de `setup.py` / `setup.cfg` dans un projet neuf.
- Paquet installable : layout `src/<pkg>/`, tests dans `tests/`.

## Typage

- Toute signature annotée, paramètres et retour.
- Syntaxe 3.12 : `list[int]`, `X | None`, `def f[T](x: T) -> T`, `type Alias = ...`, `Self`, `@override`.
- Paramètres en types abstraits (`Sequence`, `Mapping`, `Iterable`, `Protocol`), retours en types concrets.
- `object` pour « n'importe quelle valeur » ; `Any` et `cast` seulement quand le système de types ne peut pas l'exprimer.
- Données structurées : `dataclass` / `TypedDict`, pas de `dict` anonyme qui traverse les couches.
- Valider aux frontières (réseau, fichiers, env) avant de typer : jamais un `cast` sur une donnée externe.

## Idiomes et erreurs

- Pas d'état global mutable ; s'il est inévitable, préfixe `_` et accès par fonction.
- `try` réduit au strict minimum, exception la plus précise, `raise ... from err` en re-levée.
- Exceptions métier dérivées d'une exception de base du paquet.
- Docstrings : non (règle globale), sauf si le projet les exige (lib publiée, règles `D` actives).

## Logs

- `logger = logging.getLogger(__name__)` par module, formatage paresseux (`logger.info("id=%s", id_)`). `print` seulement dans une CLI.
- Une lib n'ajoute aucun handler hors `NullHandler` ; la configuration appartient à l'application.

## Async

- `asyncio.TaskGroup` plutôt que `gather`, sauf besoin de résultats partiels (`gather(..., return_exceptions=True)`). Aucun appel bloquant dans une coroutine (`asyncio.to_thread`).

## Tests

- `pytest`, `addopts = ["--import-mode=importlib"]` et `pythonpath = ["src"]` (`["."]` en layout plat) : importlib ne touche pas `sys.path` ; fixtures, `parametrize`, `tmp_path`, `monkeypatch`.
- Infra réelle via `testcontainers` plutôt que mocks DB / Redis.
