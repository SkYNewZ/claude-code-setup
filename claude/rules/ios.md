---
paths:
  - "**/*.swift"
  - "**/project.yml"
  - "**/Package.swift"
---

# iOS / Swift

Une règle projet (`.claude/rules/swift.md`) peut préciser, jamais contredire.

## Projet & tooling

- **XcodeGen** : `project.yml` commité, `.xcodeproj` gitignoré et régénéré (`xcodegen generate` après chaque édition du yml). Jamais éditer le `.xcodeproj`.
- Un bloc `schemes:` top-level **désactive** les schemes auto-générés — déclarer alors TOUS les schemes explicitement (pattern : `App` en Debug pour simulateur, `App Release` pour déploiement iPhone).
- Signing : si le projet signe en free provisioning (Personal Team `<TEAM_ID>`, `CODE_SIGN_STYLE: Automatic`) : profils 7 jours, quota 10 App IDs — App Groups, push, CloudKit, widgets **indisponibles**, ne pas en proposer.
- Logique pure (moteur, parsing, modèles) → **package SwiftPM local** testable en headless `swift test`, zéro dépendance si possible. L'app la consomme via une façade service unique.
- `xcodebuild` salit le `Package.resolved` des packages locaux → `git checkout` avant commit, jamais commiter ce churn.

## Style Swift

- Swift 6, concurrence stricte quand le projet le permet (*Default Actor Isolation = MainActor* + *Approachable Concurrency* pour une app mono-utilisateur).
- `@Observable` (jamais `ObservableObject`), `async/await` partout, `struct` par défaut, `guard` pour les sorties anticipées.
- Jamais de `catch` muet ni de `_ = err` ; `!` interdit sans justification en commentaire.
- Sous Approachable Concurrency, `nonisolated async` **hérite de l'isolation de l'appelant** ; travail bloquant → `@concurrent nonisolated`.
- Nommage : Apple API Design Guidelines. Attention aux collisions avec les types SwiftUI/GRDB (`Section`, `DatabaseError`) : qualifier ou renommer le type local avec préfixe.

## Concurrence (pièges payés)

- Toute `Task` d'animation/retry : `guard !Task.isCancelled` **dans** la boucle ET avant la mutation finale (`Task.sleep` annulé jette immédiatement, `try?` l'avale) ; `.onDisappear { task?.cancel() }` dans les conteneurs lazy.
- Remplacement d'une boucle longue (reconnexion, polling) : cancel PUIS `await task.value` avant d'en démarrer une autre, et **coalescer** les redémarrages concurrents via une unique propriété `restartTask`.
- Timing testable : injecter une closure `sleep`/clock (défaut `Task.sleep`) plutôt que dormir en dur.

## SwiftUI

- Vues extraites dès ~100 lignes. `@State` local, `@Bindable` pour les bindings sur un `@Observable`, injection par init ou `@Environment` (cohérent par projet).
- `@Entry` produit une valeur **calculée** : ne renvoyer que des singletons mémoïsés (`X.shared`), sinon chaque lecture reconstruit l'instance.
- `NavigationStack` + routage typé (`enum Route: Hashable`), jamais `NavigationView`.
- Natif d'abord (iOS 17+) : `.defaultScrollAnchor(.bottom)` plutôt qu'un scroll manuel, `ContentUnavailableView` pour les états vides, `.sensoryFeedback` pour l'haptique, String Catalogs pour la localisation.
- `.disabled` sur un `Text` d'option de `Picker` est un comportement indéfini — préférer une logique déterministe (swap/filtrage).
- Accessibilité non négociable : `.accessibilityLabel` sur tout contrôle icône-seule, `.accessibilityAddTraits(.isButton)` sur les surfaces `.onTapGesture`.

## Données

- Persistance : **GRDB** (`DatabaseQueue` + `DatabaseMigrator`) ; secrets → Keychain (`kSecClassGenericPassword`, ~40 lignes maison, pas de wrapper), préférences → UserDefaults. Jamais un secret en UserDefaults.
- Pattern stores : `@Observable` + tableau en cache UI, écriture write-through vers la DB — pas de ValueObservation tant que le volume ne l'exige pas.
- Codable et invariants : ne jamais synthétiser `Decodable` sur un type dont l'init valide (contournement silencieux) — persister les champs bruts et revalider au chargement.

## Tests

- **Swift Testing** (`@Test`/`#expect`) pour le neuf ; XCTest toléré là où il est déjà en place.
- Cible : la logique (moteur, stores, machines à états via un double de transport scripté), pas les vues. Pas de quota de couverture, pas de tests UI.
- Gate app headless : `xcodebuild test -scheme <App> -destination 'platform=iOS Simulator,name=iPhone 17'` ; une seule suite : `-only-testing:<Target>/<TypeName>` (nom du **type**, pas le libellé `@Suite`).
- `@Test(arguments:)` évalue sa collection **hors** du corps : pas de `static let` isolé MainActor dedans.
- Vecteurs externes (crypto, protocoles) : vérifiés contre deux sources indépendantes avant hardcoding ; en cas d'échec, le bug est dans le code, jamais dans le vecteur.

## Simulateur

- Terminal : build/test headless uniquement ; pilotage UI du simulateur → Claude Code Desktop.
- Clavier matériel **AZERTY** : `simctl` tape en positions QWERTY — compenser ou vérifier la saisie.
- Vérifs accessibilité : `xcrun simctl ui <UDID> content_size accessibility-extra-extra-extra-large` et `appearance dark` (remettre `medium`/`light` ensuite).
