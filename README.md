# HealthCheck

![Release](https://img.shields.io/github/v/release/vincentlauriat/HealthCheck)
![Platform](https://img.shields.io/badge/platform-macOS%2015%2B-blue)
![Tests](https://img.shields.io/badge/tests-569-brightgreen)
![License](https://img.shields.io/badge/license-MIT-green)

Application macOS native (SwiftUI) d'analyse de santé personnelle :
elle importe l'export Apple Santé et calcule, entièrement en local,
des scores composites, des piliers dédiés (sommeil, effort, corps,
entraînement) et des corrélations entre métriques. Seule connexion
réseau optionnelle : l'API Withings, si vous choisissez de connecter
votre compte — aucun autre cloud tiers.

C'est l'outil personnel d'un seul développeur, publié en source
ouverte par souci de transparence — ce n'est pas un produit avec
support.

## Sommaire

- [Fonctionnalités](#fonctionnalités)
- [Installation](#installation)
- [Sources de données](#sources-de-données)
- [Compiler depuis les sources](#compiler-depuis-les-sources)
- [Tests](#tests)
- [Release](#release)
- [Arborescence du projet](#arborescence-du-projet)
- [Documentation](#documentation)
- [Confidentialité](#confidentialité)
- [Licence](#licence)
- [Roadmap](#roadmap)

## Fonctionnalités

L'app est organisée en neuf sections :

| Section | Contenu |
|---|---|
| **Accueil** | Score de forme quotidien 0-100 calculé sur vos baselines personnelles 30 j (sommeil 35 %, FC repos 30 %, VFC 25 %, activité 10 % — énergie active **et** nombre de pas, pour qu'une journée de marche compte sans séance). Le score n'est annoncé qu'au-delà de la moitié du panier réellement mesurée : en deçà, la carte montre sa progression et ce qui débloque chaque composante. Observations générées en français, cartes jour/semaine avec deltas honnêtes (comparaison à la même portion écoulée de la semaine précédente). |
| **Sommeil** | Score de nuit 0-100 (durée vs cible 8 h, % profond, % REM, continuité), phases empilées sur 14 nuits, moyennes. |
| **Effort** | Minutes par zone cardiaque Z1-Z5 (bornées sur la FC max réellement observée), score d'effort quotidien pondéré, historique 14 j coloré par intensité. |
| **Séances** | Maître-détail : liste des 25 dernières séances groupées par semaine, et pour la séance choisie sa trace GPS sur carte MapKit avec durée, distance, allure, kcal et FC moyenne ; sans sélection, le volume hebdomadaire par activité sur 12 semaines. |
| **Entraînement** | Saison de courses : une course principale et des courses de préparation (nom, date, distance, dénivelé, plafond hebdomadaire optionnel) → plan hebdomadaire généré (volume, sortie longue avec dénivelé en trail, côtes, endurance), cycles 3 + 1 avec semaines allégées, semaines de course de préparation et récupération après les grosses courses ; rapprochement automatique des séances courues, moniteur de charge aiguë/chronique avec alertes relatives au plan. Vue d'ensemble du plan (prévu contre couru), chaque séance détaillée (jour, distance, durée, allure, FC moyenne comparée à la zone, D+ mesuré contre D+ prescrit), semaines à venir et passées dépliables. Courses modifiables sur place sans redémarrer le plan ; temps visé optionnel avec prédiction et allures cibles calculées sur vos meilleurs efforts récents. |
| **Corps** | Composition corporelle complète : poids, masses grasse/maigre, muscle, eau, os, graisse viscérale ; deltas 30 j / 1 an ancrés sur la dernière pesée ; diagramme de Sankey de la répartition du poids ; courbes poids/maigre avec bande de graisse. |
| **Corrélations** | 5 questions sur 180 j (ex. « mieux dormir améliore-t-il votre VFC du lendemain ? ») — Pearson avec garde-fous : minimum 10 paires, variance nulle refusée, avertissement corrélation ≠ causalité. |
| **Tendances** | FC repos, poids, VO₂max, sommeil — aire + moyenne mobile 7 j, périodes 1 sem → tout. |
| **Données** | Import de l'export Apple Santé (bouton ou glisser-déposer), connexion/synchro Withings, et appairage compagnon iPhone (récepteur Mac, réseau local). |

### Interface

Chaque écran suit la même lecture : une phrase qui donne le verdict (le conseil
du jour, la nuit, la pesée, la course à venir), puis ce qui l'explique
(composantes du score, zones, phases), puis l'historique. Les titres de section
sont de petits libellés en capitales ; la grande typographie est réservée aux
chiffres. Les couleurs vert / ambre / rouge ne servent qu'à juger (anneaux,
barres, badges), jamais à identifier une métrique. Les tuiles du jour portent
une sparkline des sept derniers jours, les graphiques se lisent au survol
(date et valeur), la fraîcheur de la dernière synchronisation est affichée en
permanence sous la barre latérale, ⌘1 à ⌘9 ouvrent les sections et ⌘, ouvre
la fenêtre Réglages (sources connectées, mises à jour automatiques). Les
composants vivent dans `HealthCheck/Views/Design/` ; mode clair et sombre sont
tous deux pris en charge.

## Installation

Télécharger le DMG signé Developer ID et notarisé Apple depuis les
[releases GitHub](https://github.com/vincentlauriat/HealthCheck/releases),
l'ouvrir et glisser HealthCheck.app dans Applications. Aucun
avertissement Gatekeeper.

## Sources de données

**Export Apple Santé** (obligatoire pour l'historique complet) :
sur iPhone, app Santé → photo de profil → « Exporter toutes les données
de santé » → transférer le `.zip` au Mac (AirDrop, iCloud Drive) → le
déposer sur l'écran Données. L'import est *idempotent* : réimporter le
même export n'insère rien deux fois. Testé à l'échelle réelle : 844 Mo,
1,8 M d'enregistrements, ~10 min.

> macOS n'a **aucun accès HealthKit** (vérifié empiriquement jusqu'à
> macOS 27 beta : le framework se lie mais `isHealthDataAvailable()`
> renvoie `false`). L'export manuel est la seule voie pour les données
> Apple Watch/iPhone.

**API Withings** (optionnelle, recommandée si vous avez une balance
Withings) : synchronisation directe du cloud Withings — y compris
muscle, eau, os et graisse viscérale, qui n'existent pas dans
HealthKit et ne seront jamais dans l'export Apple. Auto-synchro au
lancement (au plus une fois par 12 h). Configuration :
[docs/withings-setup.md](docs/withings-setup.md).

**iPhone (compagnon)** — *app iOS livrée (validation sur iPhone en
cours)* : synchronisation directe depuis l'iPhone en réseau local,
sans passer par l'export zip. Le récepteur côté Mac (serveur,
appairage par code à 6 chiffres, ingestion idempotente) et l'app
compagnon iOS (lecture HealthKit, appairage, synchro manuelle et en
arrière-plan) sont tous les deux livrés et testés unitairement ; la
validation sur un iPhone physique reste à faire. L'app iOS affiche
aussi ses propres analyses, calculées localement sur le téléphone et
indépendantes de l'appairage : conseils et forme du jour, activité,
sommeil, entraînement, séances avec trace GPS, tendances, corrélations
et corps (poids et masse grasse lus dans Santé, jamais envoyés au Mac). Voir
[docs/companion-setup.md](docs/companion-setup.md).

**Widgets et Siri (iPhone)** : sur l'écran d'accueil, un widget Forme (score
du jour), un widget Nuit (durée, score, phases) et un widget Aujourd'hui
(forme, nuit, poids et bouton « Synchroniser » vers le Mac) ; sur l'écran
verrouillé, une jauge de forme et un bandeau forme + nuit. Toucher un widget
ouvre sa section. Siri répond sans ouvrir l'app à « Quel est mon score de
forme dans HealthCheck ? », « Comment était ma nuit dans HealthCheck ? » et
« Où en est mon poids dans HealthCheck ? ». Un chiffre ancien porte toujours
sa date. Les widgets lisent un petit résumé déposé par l'app, jamais la base.
*Restent à vérifier sur appareil : la phrase Siri et le bouton
« Synchroniser » app fermée.*

L'app iOS reprend le système de design du Mac (« Cockpit » : en-têtes en
petites capitales, cartes, anneaux, pastilles d'état, mêmes couleurs, avec
leurs variantes sombres), partagé dans `HealthCheckShared/Design/`. Il est
accessible : couleurs à 4,5:1 en clair comme en sombre, avec des variantes
pour « Augmenter le contraste » ; chiffres et anneaux qui suivent la taille
du texte (Dynamic Type) ; titres de section annoncés comme en-têtes par
VoiceOver, anneaux nommés, graphiques résumés et lisibles en graphique
audio ; animations coupées par « Réduire les animations ». La mise
en page dépend uniquement de la largeur mesurée de la fenêtre, jamais du
modèle d'appareil : onglets sous 600 points (iPhone en portrait, Duo
plié), barre latérale à partir de 600 points (repliée par défaut, visible
à partir de 900 points, comme sur le Duo déplié en paysage), et chaque
écran a une version étroite et une version large (colonnes latérales de
260 points). L'app tourne librement (portrait, paysage gauche et droite) ;
tourner, plier ou déplier garde la section, la séance choisie et la
position de défilement. Les graphiques affichent la valeur sous le doigt
(appui maintenu puis glissement ; un glissement vertical parti d'un
graphique fait défiler l'écran). *Vérifié au simulateur par les tests
d'interface (voir [Tests](#tests)) : iPhone 18 Pro en portrait et dans les
deux paysages, iPhone 18 Pro Max en paysage, rotation, mémoire des onglets,
relance à froid, gestes sur les graphiques. Restent à vérifier sur
appareil : le geste physique du pli et le Duo déplié, VoiceOver écouté à
l'oreille, la découverte Bonjour et la livraison en arrière-plan.*

## Compiler depuis les sources

Prérequis : Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`).

```bash
git clone https://github.com/vincentlauriat/HealthCheck.git
cd HealthCheck
xcodegen generate          # obligatoire après tout ajout/retrait de fichier
open HealthCheck.xcodeproj # scheme HealthCheck (macOS) ou HealthCheckCompanion (iOS)
```

La dépendance GRDB (SQLite) est résolue par SPM à la première ouverture.

Le scheme macOS **HealthCheck** compile tel quel : la signature de
code y est désactivée (`CODE_SIGNING_ALLOWED: NO` dans `project.yml`).
Le scheme iOS **HealthCheckCompanion** pointe en revanche vers
l'équipe Apple Developer de l'auteur (`DEVELOPMENT_TEAM: KFLACS69T9`,
`CODE_SIGN_STYLE: Automatic`) — pour le compiler, remplacer cette
valeur par votre propre identifiant d'équipe dans `project.yml` (cible
`HealthCheckCompanion` → `settings` → `DEVELOPMENT_TEAM`), puis
relancer `xcodegen generate`.

## Tests

```bash
xcodebuild test -scheme HealthCheck -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO
# iOS : remplacer <simulateur> par un nom listé par `xcrun simctl list devices available`
xcodebuild test -scheme HealthCheckCompanion -destination 'platform=iOS Simulator,name=<simulateur>'
```

Tests d'interface iOS (XCUITest), dans leur propre scheme pour que les
tests unitaires ne paient pas le chargement de la base (~35 s par
lancement de l'app) :

```bash
TEST_RUNNER_HC_FIXTURE_DB=<copie de health.sqlite> \
TEST_RUNNER_HC_FIXTURE_ROUTES=<copie du dossier routes/> \
xcodebuild test -scheme HealthCheckCompanionUITests \
    -destination 'platform=iOS Simulator,name=<simulateur>' \
    -collect-test-diagnostics never
```

`xcodebuild` transmet les variables `TEST_RUNNER_*` au lanceur de tests,
qui les passe à l'app (crochets DEBUG `HC_FIXTURE_*`, voir
[ARCHITECTURE](ARCHITECTURE.md)). Sans base, les tests sont sautés. Ils
couvrent : la coquille en paysage (barre latérale repliée à 600–899 points,
ouverte à partir de 900, le pied de la barre latérale qui ne recouvre
aucune ligne), la séance (gardée à côté de la liste en paysage), le défilement de l'Accueil et la
période des Tendances gardés à la rotation, la mémoire des onglets, la
restauration de la séance à la relance à froid, la feuille des Réglages,
les gestes sur un graphique (glissé vertical rapide et lent, sur et hors
graphique ; appui maintenu puis glissé horizontal), et un audit
d'accessibilité en simple relevé, écran par écran
([docs/superpowers/a11y-baseline-2026-12.md](docs/superpowers/a11y-baseline-2026-12.md),
avant et après la première vague).
Les tests liés à une largeur se sautent eux-mêmes sur un autre appareil :
ceux de la barre repliée sur un iPhone 18 Pro, celui de la barre ouverte
sur un Pro Max. Chaque état est joint en capture au `.xcresult`
(`xcrun xcresulttool export attachments`) ; les captures en paysage sortent
pivotées d'un quart de tour. Compter une vingtaine de minutes.

Côté Mac le drapeau `CODE_SIGNING_ALLOWED=NO` est nécessaire (la
signature se fait à part dans `Scripts/release.sh`) ; côté iOS il ne
faut **pas** le passer, sans quoi l'app hôte perd l'accès au trousseau
et les tests du Keychain échouent.

363 tests côté Mac, tous sur les moteurs purs (scores, zones,
corrélations, mapping Withings, parsing GPX, dédoublonnage, plan
d'entraînement/rapprochement des séances/moniteur de charge), le store
et la synchro compagnon (appairage, routeur HTTP, ingestion
idempotente). Les moteurs d'analyse sont volontairement découplés de
SwiftUI pour rester testables au centième près. Côté iOS, 206 tests
(mapping HealthKit, ancres, moteur de synchro, client Mac, stockage
local, view models des écrans, conseils/forme locaux, règles de mise en
page, navigation et mémoire de défilement lors d'une rotation ou d'un
pli, lecture tactile des graphiques) ; la découverte Bonjour et la livraison en arrière-plan ne
sont validables que sur appareil (voir
[docs/companion-setup.md](docs/companion-setup.md)).

## Release

```bash
./Scripts/release.sh
```

Pipeline complet : build Release, staging sans xattrs, signature
Developer ID avec Hardened Runtime, DMG dans `release/`, notarisation
Apple (`--wait`), staple, vérification `spctl`. La notarisation
utilise une clé API App Store Connect si `NOTARY_KEY_ID`,
`NOTARY_ISSUER_ID` et `NOTARY_KEY_PATH` sont définies (ou lues depuis
`~/.config/notarytool/api-key.env`), et sinon le profil trousseau
`notarytool`. Voir les prérequis
(certificat, profil notarytool) en tête du script.

`IDENTITY` (certificat Developer ID) et `NOTARY_PROFILE` (profil
trousseau `notarytool`) sont ceux de l'auteur par défaut et ne
fonctionneront pour personne d'autre ; le script les lit depuis des
variables d'environnement du même nom, à surcharger avec votre propre
identité de signature et votre propre profil de notarisation pour
produire une release depuis un fork.

## Arborescence du projet

```
HealthCheck/
├── HealthCheck/
│   ├── Models/          # HealthRecord, Workout, SleepRecord (+ clés de dédoublonnage)
│   ├── Import/          # Parseur SAX, zip, importeur, GPX, client Withings, serveur compagnon
│   ├── Store/           # HealthStore (SQLite/GRDB), SourcePriorityResolver
│   ├── Analysis/        # Moteurs purs : scores, zones FC, corrélations, Sankey…
│   ├── ViewModels/      # Un par section, @MainActor, chargement unique
│   ├── Views/           # SwiftUI + Swift Charts + Sankey maison
│   │   ├── Training/    # Écran Entraînement découpé (héros, saison, vue d'ensemble, semaines, formulaire)
│   │   ├── Workouts/    # Séances en maître-détail (liste, détail, vue d'ensemble, carte)
│   │   └── Body/        # Corps (héros, graphiques, objectif)
│   └── Debug/           # SnapshotRunner : captures des écrans avec la base locale (builds Debug)
├── HealthCheckShared/    # Partagé Mac/iOS : DTO d'échange, protocole compagnon, moteurs, store, view models
│   └── Design/          # Système de design commun : thème, composants (tuiles, anneaux, cartes de graphique)
├── HealthCheckTests/    # 363 tests (moteurs + store + mapping + synchro compagnon + entraînement)
├── Companion/            # App iOS (HealthKit, synchro, appairage, UI)
├── Widgets/              # Extension widgets iPhone (WidgetKit)
├── WidgetShared/         # Partagé app iOS / widgets : résumé, textes, vues, action Synchroniser
├── CompanionUITests/     # tests d'interface XCUITest (scheme HealthCheckCompanionUITests)
├── CompanionTests/       # 262 tests (mapping HealthKit, ancres, synchro, stockage local, view models, mise en page, navigation)
├── Scripts/release.sh   # Release signée + notarisée
├── docs/                # Guides + specs de conception
└── project.yml          # Source de vérité XcodeGen (le .xcodeproj est généré)
```

## Documentation

- [ARCHITECTURE.md](ARCHITECTURE.md) — architecture détaillée en
  français ([version anglaise](ARCHITECTURE_EN.md), source de vérité)
- [docs/withings-setup.md](docs/withings-setup.md) — configurer la
  synchro Withings
- [docs/companion-setup.md](docs/companion-setup.md) — installer et
  appairer l'app compagnon iOS
- [docs/METHODOLOGY.md](docs/METHODOLOGY.md) — méthodologie de calcul
  des scores et métriques
- [docs/superpowers/specs/](docs/superpowers/specs/) — specs de
  conception d'origine (import/dashboard, tendances)

## Confidentialité

Toutes les données restent en local sur le Mac, dans
`~/Library/Application Support/HealthCheck/` : la base SQLite
(`health.sqlite`), les traces GPX (`routes/`), le jeton Withings
(`withings-tokens.json`) et le jeton d'appairage du compagnon iPhone
(`companion-token.json`, chmod 600 — côté iPhone ce même jeton vit
dans le trousseau iOS). Aucune télémétrie, aucun compte HealthCheck :
la seule requête réseau sortante part vers l'API Withings, uniquement
si vous connectez votre compte Withings. La synchro avec l'app compagnon
iPhone passe exclusivement par le réseau local (découverte Bonjour,
`_healthcheck._tcp`) — jamais par Internet. Rien n'est committé : les
identifiants et jetons vivent hors du dépôt.

Au premier lancement, le compagnon iPhone explique ce qu'il lit dans Santé et
où vont les données avant que iOS ne demande l'accès. Sur le Mac, le serveur
de synchronisation n'écoute le réseau local qu'une fois un iPhone appairé, ou
quand vous lancez un appairage : l'invite d'accès au réseau local de macOS
n'apparaît donc qu'à ce moment-là.

Les deux apps embarquent un manifeste de confidentialité
(`PrivacyInfo.xcprivacy`) : aucun pistage, aucune donnée collectée, et la
seule API à justifier est `UserDefaults`, pour les préférences de l'app.

## Licence

Ce projet est distribué sous licence MIT — voir [LICENSE](LICENSE).

## Roadmap

- [x] Spec 1 — import + dédoublonnage + stockage + dashboard quotidien
- [x] Spec 2 — tendances long terme (FC repos, poids, VO2 max, sommeil)
- [x] Score de forme + insights + redesign des scores et cartes
- [x] Piliers Sommeil (phases, score de nuit) et Effort (zones FC, strain)
- [x] Pilier Corps — composition corporelle + Sankey de répartition
- [x] Synchro API Withings — muscle, eau, os, graisse viscérale en direct
- [x] Spec 3 — écran Séances + traces GPX sur carte MapKit
- [x] Spec 4 — corrélations santé (Pearson sur 180 j, 5 questions)
- [x] Release v1.0.0 signée et notarisée
- [x] Release v1.1.0 signée et notarisée (compagnon iOS + plans d'entraînement)
- [x] Release v1.2.0 — mise à jour automatique via Sparkle (double vérification Developer ID + EdDSA), dépôt ouvert, `docs/METHODOLOGY.md`
- [x] (Optionnel) App compagnon iOS pour supprimer l'export manuel — récepteur Mac + app iOS livrés (serveur, appairage, ingestion, lecture HealthKit, synchro manuelle/arrière-plan) ; validation sur iPhone physique restante
- [x] Écran Entraînement — objectif de course, plan hebdomadaire (`TrainingPlanner`), rapprochement des séances (`SessionMatcher`), moniteur de charge relatif au plan (`TrainingLoadMonitor`)
- [x] Onglet Conseils côté Companion iOS — forme, conseil du jour, tendance VO2max calculés localement, indépendants de l'appairage Mac
- [x] Planification de saison — courses principale et de préparation, cycles 3 + 1, plafonds de volume (`TrainingPlanner`, migration `race_goal`)
- [x] Companion iOS complet — cinq onglets d'analyse locale (activité, sommeil, entraînement, séances, tendances, corrélations, corps)
- [x] Score de forme qui refuse de conclure sur trop peu de mesures, affiche ce qui manque et intègre les pas
- [x] Entraînement lisible — vue d'ensemble, détail de chaque séance, semaines passées ; courses modifiables sur place ; allures cibles pour un temps visé (`PaceEngine`) ; D+ mesuré lu et vérifié
- [x] Release v1.3.0 — interface Mac redessinée sur un système de design commun, entraînement détaillé, allures cibles, D+ mesuré, compagnon sur grand écran
- [x] Compagnon iOS sur le système de design du Mac — mise en page selon la largeur, rotation libre, iPhone Duo plié/déplié, lecture tactile des graphiques (validation sur appareil restante)
- [x] Finitions HIG — accueil avant l'accès à Santé, rédaction homogène (vouvoiement, VFC, VO₂max), icône sombre et teintée, fenêtre Réglages du Mac, retours haptiques, manifestes de confidentialité, teintes de métrique à 3:1
