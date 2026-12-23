# Photalchemy

**Explore the real world. Turn photos into cards. Fight your way home.**

Photalchemy is a **location-based, turn-based card game for mobile** where the places you visit and the photos you take shape your deck. The game combines real-world exploration, photo-based card generation, and strategic dungeon battles.

> **Project status (Team Lunerya — No. T13):** **P1 Skeleton & Live Firebase Auth/Firestore verified on `main`.** The navigable Flutter app (`Explore`, `Cards`, `Battle`, `Account`), `AppController` (`ChangeNotifier`) state management, live `FirebaseAuthRepository` (`firebase_auth`) and `CloudFirestoreGateway` (`cloud_firestore`) with deployed default-deny `firestore.rules` (plus credential-free in-memory fallback for CI), deterministic color-to-card pipeline, turn-based `BattleEngine`, FCM notification opt-in scaffolding, 93 unit/widget tests, 1 end-to-end integration test, CI workflow, and 3 P1 ADRs are merged on `main`. Track A grouped YOLO rarity-classifier evaluation is complete; Track B live LLM tool-calling remains in progress.

## The Story

You are an alchemist whose experiment goes wrong, leaving you trapped inside a mysterious dungeon. Your bag is more than an ordinary bag: it connects the dungeon to the real world.

Use that connection to bring the world into your adventure. Capture photos, transform them into cards, defeat enemies, grow stronger, and find a way home.

## Core Gameplay

1. **Explore** — Visit different places in the real world.
2. **Capture** — Take photos using your phone.
3. **Transmute** — Convert each photo into a playable card based on its visual properties.
4. **Build a strategy** — Choose when to attack, defend, stun, or reflect an enemy's move.
5. **Battle** — Progress through turn-based dungeon encounters and improve your collection.

### Photo-to-Card System

The proposed card-generation system analyzes **color distribution and intensity** in an image rather than relying on full object recognition. Those visual properties help determine the resulting card's type or attributes.

Location contributes to **card rarity and power**. Repeatedly taking pictures in the same area may yield weaker cards, while exploring unfamiliar places should offer better opportunities. The exact distance thresholds and balance rules are still being designed.

### Card Classes

The initial design includes four core card classes:

| Class | Role |
| --- | --- |
| **Attack** | Deal damage to enemies. |
| **Defense** | Reduce or block incoming damage. |
| **Stun** | Disrupt an enemy's turn or action. |
| **Reflect** | Turn an opponent's attack back against them. |

Further card attributes, effects, and balancing rules are subject to prototyping.

### Dungeon Battles

Combat is designed around **turn-based card choices**, with enemies that respond to the player's strategy. The planned tool-calling language-model agent (Track B) may propose legal actions but cannot alter battle rules or use hidden player information. Track A is the separate on-device YOLO rarity classifier.

## Why Photalchemy?

Many mobile games can be played without ever changing your surroundings. Photalchemy aims to make *going somewhere new* part of the game: exploring your city becomes a meaningful way to expand your deck.

Instead of rewarding players for repeatedly photographing one spot, the design encourages discovery and variety.

## COMP205 Project Requirements

Photalchemy is being developed as a four-person term project for **COMP205 Mobile Programming** at Abdullah Gül University (Fall 2026). Its planned implementation must satisfy the course requirements in addition to its gameplay goals.

| Area | Planned implementation / required evidence |
| --- | --- |
| Mobile application | Flutter and Dart |
| Backend | Firebase Authentication, Cloud Firestore and Firebase Cloud Messaging (FCM) |
| Track A — own-trained ML/DL | Fine-tune an on-device YOLO image classifier for four rarity labels; evaluate with grouped five-fold validation, at least five seeds, simple baselines, bootstrap confidence intervals and a model card |
| Track B — Generative AI | Develop a tool-calling dungeon enemy agent and evaluate at least **20** predefined scenarios/queries |
| Engineering quality | Automated tests, GitHub Actions continuous integration and code reviews |
| Deliverables | Signed release APK, README, `TEAM.md`, `AGENTS.md` and AI Decision Records (ADRs) |

**Important:** Track A's fine-tuned YOLO classifier is integrated on-device and has a grouped evaluation; its pseudo-labels are derived from image colorfulness, so the scores measure agreement with that rule rather than independently verified rarity. Track B still requires an actual generative tool-calling agent.

The syllabus requires **both AI tracks in depth for a four-person team**. P1, P2 and P3 each require **three ADRs**, documenting an AI prompt, the resulting code change and at least one rejected suggestion with justification. Everyone must understand and be able to explain their own contributions at the individual oral defense.

## Development Roadmap

Dates follow the COMP205 Fall 2026 syllabus. Tasks are planned, not yet completed.

### P1 — App Skeleton, Backend and CI (13 November 2026)

- [x] Agree on gameplay rules and interfaces between modules.
- [x] Create Flutter screens, routes and mock card/battle data (Ali).
- [x] Set up Firebase Authentication, Firestore models/security rules and notification scaffolding (Şükrü).
- [x] Prototype deterministic photo features, define enemy-policy observation schema and synthetic battle dataset/evaluation protocol (Serhat + Kadir).
- [x] Implement a testable turn-based battle-state skeleton and mock enemy actions (Kadir).
- [x] Configure CI, automated tests, repository documentation and P1 ADRs (Serhat + Şükrü, with contributions from everyone).

### P2 — AI Implementation Progress (25 December 2026)

- [x] Train and evaluate the YOLO rarity classifier (Track A) with grouped validation, five seeds, baselines, group-bootstrap confidence intervals and a model card; see [`ml/rarity-evaluation/20261222-043201/`](ml/rarity-evaluation/20261222-043201/) (Serhat).
- [x] Implement the tool-calling enemy agent, its guarded battle tools and a 20+ case evaluation set; see [`evaluation/TRACK_B_EVALUATION.md`](evaluation/TRACK_B_EVALUATION.md) and [`evaluation/live_track_b_results.json`](evaluation/live_track_b_results.json) (Kadir / Track B).
- [x] Integrate camera capture, card inventory and battle UI with live game state (Ali).
- [x] Connect persisted cards, user data and location-aware rarity to backend services (local-only KVKK coarse location policy, Cloud Firestore cards/profiles/battle history; live FCM SDK push adapter deferred to P3) (Şükrü).
- [x] Run end-to-end integration tests and prepare P2 ADRs (all members).

### P3 — Code Freeze (3 January 2027, 23:59)

- [ ] Complete the exploration → capture → transmutation → battle loop.
- [ ] Finish usability, privacy, security and gameplay-balance checks.
- [ ] Verify CI and release a signed installable Android APK.
- [ ] Finalize `README.md`, `TEAM.md`, `AGENTS.md`, model card, evaluations and P3 ADRs.
- [ ] Prepare final demonstration and individual code explanations.

**Final demos and oral defenses:** 4 and 6 January 2027, according to the syllabus.

## Repository Structure and Team Workflow

Development uses **short-lived feature branches**, GitHub Issues and reviewed pull requests. **Do not push directly to `main`.** At least one other team member must approve and CI must pass before a squash merge. GitHub branch protection must also be enabled to enforce this policy.

- [Contributor workflow and branch-protection setup](CONTRIBUTING.md)
- [Security policy and vulnerability reporting](SECURITY.md)
- [Code quality gates and release criteria](QUALITY.md)
- [Testing strategy and verification commands](TESTING.md)
- [Data minimization and privacy design](PRIVACY.md)
- [Team working agreement and responsibilities](TEAM.md)
- [Proposed module structure and data flow](docs/ARCHITECTURE.md)
- [Firebase foundation, security rules and P1 emulator demo walkthrough](docs/FIREBASE_AND_DEMO.md)
- [Card-domain contract proposal](docs/CARD_CONTRACT.md)
- [Track A training and evaluation plan](ml/TRACK_A_PLAN.md)
- [AI coding assistant instructions](AGENTS.md)
- [AI Decision Record guidance](docs/adr/README.md)
- [Track A model workspace](ml/README.md) and [Track B evaluation workspace](evaluation/README.md)

Code owners are listed in [`.github/CODEOWNERS`](.github/CODEOWNERS); their review requests require appropriate GitHub repository access.

## Getting Started

Photalchemy's **P1 Flutter application** provides the 4-tab navigation shell (`Explore`, `Cards`, `Battle`, `Account`), [`AppController`](lib/app/app_controller.dart) (`ChangeNotifier`) state management, deterministic color-to-card generation, simultaneous turn-based combat engine with [`SafeFallbackEnemyPolicy`](lib/features/battle/domain/enemy_policy.dart), rule-enforced Firestore profile/card repositories, and FCM notification opt-in scaffolding. See [`docs/FIREBASE_AND_DEMO.md`](docs/FIREBASE_AND_DEMO.md) for the step-by-step **P1 Emulator Demo Walkthrough** and [`docs/P1_REPORT.md`](docs/P1_REPORT.md) for the **Team Lunerya (T13) P1 Milestone Report**.

Run locally on an Android emulator:

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
flutter test -d flutter-tester integration_test
flutter run
```

## Team and Responsibilities

The four team members each own a primary area, while reviewing and supporting other systems. **All members are expected to write code, participate in reviews, and understand the full gameplay and data flow.**

| Member | Role | Primary responsibilities |
| --- | --- | --- |
| [Serhat Yavuz](https://github.com/serhatvs) | **AI/ML & Architecture Lead** | Track A YOLO rarity classifier, dataset/evaluation and model card; color-to-card logic; architecture and interfaces; AI Decision Records and quality coordination |
| [Ali Çavdar](https://github.com/cavdara549-create) | **Flutter & UI/UX Lead** | Navigation, visual design, camera capture, card collection, battle screens and animations; widget tests and release interface |
| [Şükrü Öztürk](https://github.com/sukrucanozturk98) | **Backend & Cloud Lead** | Firebase Auth, Firestore, security rules, notifications, player profiles and card persistence; location-based rarity, backend tests and CI support |
| [Kadir Zongur](https://github.com/kadirzongur64-byte) | **Gameplay & GenAI Lead** | Turn-based battle engine, card effects, dungeon encounters, enemy tool-calling agent (Track B), its 20+ evaluation scenarios and gameplay tests |

### Shared Ownership / Review Matrix

| Subsystem | Primary owner | Supporting member |
| --- | --- | --- |
| Photo color statistics and card generation | Serhat | Ali |
| Trained YOLO rarity classifier (Track A) | Serhat | Ali |
| Card generation and attributes | Serhat | Kadir |
| Flutter UI, camera and navigation | Ali | Serhat |
| Battle screens and animations | Ali | Kadir |
| Firebase authentication and persistence | Şükrü | Ali |
| Location / rarity validation | Şükrü | Serhat |
| Turn-based battle engine | Kadir | Ali |
| GenAI enemy agent and tool safety | Kadir | Serhat |
| Automated tests and CI | Serhat | Şükrü |
| Signed Android APK | Ali | Şükrü |
| Documentation and ADRs | All members | Serhat coordinates |

These are the current **proposed ownership assignments** and may be refined as the team finalizes its architecture. Detailed working agreements, review expectations and communication rules belong in `TEAM.md`.

## License

Distributed under the [MIT License](LICENSE).
