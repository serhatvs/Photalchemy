# Test Strategy — Photalchemy

> The repository includes a runnable Flutter application and automated unit/widget test suite verified in GitHub Actions CI. See [`docs/FIREBASE_AND_DEMO.md`](docs/FIREBASE_AND_DEMO.md) for the P1 emulator walkthrough and Firestore security-rule test details.

**Coordination:** Serhat (quality), with Kadir (gameplay/agent), Şükrü (backend), and Ali (UI).

## Testing pyramid and ownership

| Level | Target and examples | Owner |
| --- | --- | --- |
| Unit / pure domain | Card classification constraints, legal stat ranges, combat turn order, stun duration, reflect edge cases, repeatability | Serhat + Kadir |
| Widget | Auth error states, camera permission-denied screen, inventory/empty states, battle controls and accessibility | Ali |
| Service / repository | Mock Firebase repositories, offline retries, auth failures, invalid card writes, persisted inventory isolation | Şükrü |
| Firebase rules | Authenticated owner allowed; unauthenticated and cross-user reads/writes rejected; invalid writes blocked | Şükrü |
| Track A evaluation | Rarity-classification data/label provenance, grouped five-fold evaluation, at least five training seeds, simple baselines, group-bootstrap 95% intervals and model card | Serhat |
| Track B evaluation | At least 20 fixed scenarios with legal/illegal actions, malformed tool calls, timeouts, prompt injection and deterministic fallback | Kadir |
| End-to-end | Sign in → choose/capture image → receive card → inspect collection → battle, including denial/offline paths | All |

## Local checks

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
flutter test -d flutter-tester integration_test
flutter test --coverage
```

`integration_test/app_test.dart` runs headlessly via `flutter-tester` in local checks and CI, and can also be run on an Android emulator/device. Do not require cloud credentials in normal PR unit/widget tests; use test doubles (`RuleEnforcingInMemoryFirestoreGateway`) or local emulators and disposable test accounts rather than production data.

To test deployed `firestore.rules` directly against the Firebase Emulator Suite, start the local Auth/Firestore emulators (`firebase emulators:start --only auth,firestore`). Rule tests must assert both **allowed** and **denied** paths. Note that GitHub Actions CI currently validates rule invariants through `RuleEnforcingInMemoryFirestoreGateway` unit tests rather than spinning up the Java-based Firebase Emulator Suite.

## CI acceptance

`.github/workflows/ci.yml` enforces a multi-job CI pipeline on pushes and pull requests to `main`, gated by the required `verify` status check across seven specialized jobs:

- `governance-and-security`: verifies required governance and AI evaluation deliverables, blocks committed credentials/keystores or leaked API keys, validates JSON artifacts, and checks `firestore.rules` privacy/default-deny invariants.
- `flutter-static-analysis`: runs `dart format --output=none --set-exit-if-changed lib test integration_test` and `flutter analyze --fatal-infos`.
- `flutter-unit-and-coverage`: runs `flutter test --coverage --reporter expanded` and uploads `coverage/lcov.info` as a build artifact.
- `flutter-integration`: runs `flutter test -d flutter-tester integration_test`.
- `android-apk-build`: builds both `app-debug.apk` and `app-release.apk` (verifying Gradle, R8/ProGuard keep rules, and native plugin packaging) and uploads the release APK artifact.
- `python-ml-tests`: syntax-checks all ML scripts (`py_compile`) and runs `python -m unittest discover -s . -p "test_*.py" -v`.
- `firestore-rules-check`: compiles `firestore.rules` offline against the Firebase Firestore Emulator (`firebase-tools emulators:exec`).

**Required for every PR:** relevant local test results or a reason the check cannot yet run, updated tests for changed behavior, review approval and passing CI. New failing tests do not get skipped silently.

## Critical edge-case checklist

- Zero, negative or overflow-like damage; HP never below allowed bounds; reflect cannot loop indefinitely.
- Stun applied/expired at turn boundaries; no duplicate turns; agent cannot choose impossible moves.
- Empty deck/inventory; duplicate photo or repeat location; invalid/huge or permission-denied photo.
- Firebase token expired, offline state, denied cross-user access, write conflicts or duplicate requests.
- No location permission and no GPS/emulator signal; no upload without consent.
- GenAI malformed JSON/tool args, prompt injection from an untrusted field, provider outage and timeout.
- Trained enemy sees no hidden information; bad/missing action scores; match-level leakage across simulations, seeds or opponent strategies.

## Evidence for P1/P2/P3

Keep reproducible test setup, evaluation fixtures and sanitized results in the repository where possible. Use synthetic or consented data; no private photos, exact locations, API keys or raw personal logs in test fixtures. Reference issue/PR IDs for important fixed bugs and newly added regression tests.

Release verification requires a clean install of the **signed APK** on a fresh emulator/device, smoke testing of the full MVP, and an explanation of features unavailable offline.
