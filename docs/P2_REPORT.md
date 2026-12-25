# COMP 205 — Milestone P2 Report (Visual-First Final Summary on `main`)

**Course:** COMP 205 Mobile Programming (Fall 2026)  
**Team:** Lunerya (Team **T13**) | **Project:** Photalchemy  
**Repository:** https://github.com/serhatvs/Photalchemy (`main` @ [`36d6039`](https://github.com/serhatvs/Photalchemy/commit/36d6039))  
**Signed Release APK:** [Photalchemy P2 Release `p2-v0.2.0`](https://github.com/serhatvs/Photalchemy/releases/tag/p2-v0.2.0) ([Direct `.apk`](https://github.com/serhatvs/Photalchemy/releases/download/p2-v0.2.0/photalchemy-p2-v0.2.0-release.apk) · `CN=Team Lunerya T13`)  
**Green CI on `main`:** [GitHub Actions Run `51283890882`](https://github.com/serhatvs/Photalchemy/actions/runs/51283890882) (8 / 8 Jobs Green)  
**Screen Recording:** [photalchemy_p2_demo.mp4](https://github.com/serhatvs/Photalchemy/releases/download/p2-v0.2.0/photalchemy_p2_demo.mp4) (22s Android walkthrough)  
**Milestone:** P2 — AI Implementation Progress | **Report Date:** 25 December 2026  

---

## Key Metrics at a Glance

| P2 PRs Merged on `main` | GitHub Actions CI | Automated Tests | Track A (In-App ONNX) | Track B (In-App Gemini) | P2 ADRs |
| :---: | :---: | :---: | :---: | :---: | :---: |
| **4 / 4 Merged** (`#23, #27, #29, #31`) | **8 / 8 Green** ([`51283890882`](https://github.com/serhatvs/Photalchemy/actions/runs/51283890882)) | **175** Unit + **2** E2E + **6** Py | **89.53% Acc** (`25` CV fits) | **22 / 24 Pass** (`91.67%`) · **100% Legal** | **5 ADRs** ([`docs/adr/`](https://github.com/serhatvs/Photalchemy/tree/main/docs/adr)) |

---

## 1. Milestone P2 Deliverable Status & In-App Deep AI Integration

> **Both Deep AI Tracks Run Live Inside the Android App (Team Size = 4):**
> - **Track A (In-App On-Device ML):** `OnnxRarityScoreService` executes [`assets/models/rarity_model.onnx`](https://github.com/serhatvs/Photalchemy/blob/main/assets/models/rarity_model.onnx) (`5.89 MB`) locally via `flutter_onnxruntime` during photo capture/gallery transmutation (`ExplorePage` → `CollectionPage`).
> - **Track B (In-App Tool-Calling GenAI):** `FirebaseAiToolCallingClient` (`gemini-3.5-flash-lite`, wired in [`lib/main.dart`](https://github.com/serhatvs/Photalchemy/blob/main/lib/main.dart)) runs inside `SafeFallbackEnemyPolicy` during live `BattlePage` dungeon combat via 4 whitelisted tools (`GuardedBattleToolExecutor`).

| Deliverable Area | Status on `main` (25 Dec 2026) | Key Evidence & Direct Links |
| --- | --- | --- |
| **Backend, Immutable Battles & FCM** | **Merged** ([PR #23](https://github.com/serhatvs/Photalchemy/commit/89d0d78)) | Owner-only immutable `/users/{uid}/battles/{battleId}` (`allow update: if false`), `BattleHistoryRepository`, opt-in FCM alerts, [`firestore.rules`](https://github.com/serhatvs/Photalchemy/blob/main/firestore.rules) |
| **Post-P1 Cleanup & Docs** | **Merged** ([PR #27](https://github.com/serhatvs/Photalchemy/commit/4f7d8a0)) | Removed 9 `.gitkeep` files; aligned `TEAM.md`, `QUALITY.md`, `TESTING.md`, `ml/`, `evaluation/` |
| **KVKK Zero-Cloud Location, EXIF Strip, ONNX YOLO & Pixel-Art UI** | **Merged** ([PR #29](https://github.com/serhatvs/Photalchemy/commit/1ff8ff2)) | `LocationPermission.denied` opt-in default, local `_localCellCaptureCounts`, `hasOnly` cloud rule, RAM 224×224 EXIF strip (`PhotoCaptureService`), `rarity_model.onnx`, pixel-art 4-card combat UI |
| **Track A — Own-Trained YOLO11n-cls & Grouped CV** | **Merged** ([PR #29](https://github.com/serhatvs/Photalchemy/commit/1ff8ff2)) | 90,000 LHQ images, 5 grouped folds × 5 seeds (`25` fits), 1,000 bootstrap 95% CIs ([`ml/RARITY_MODEL_CARD.md`](https://github.com/serhatvs/Photalchemy/blob/main/ml/RARITY_MODEL_CARD.md)) |
| **Track B — Firebase AI Logic Tool-Calling Agent** | **Merged** ([PR #31](https://github.com/serhatvs/Photalchemy/commit/36d6039)) | `gemini-3.5-flash-lite` + 4 guarded tools + `SafeFallbackEnemyPolicy` + 24-case live eval ([`evaluation/TRACK_B_EVALUATION.md`](https://github.com/serhatvs/Photalchemy/blob/main/evaluation/TRACK_B_EVALUATION.md)) |
| **Signed Release APK & CI Gate** | **Published & Green** | Signed with `CN=Team Lunerya T13` (`SHA-256: 6BA94F1DF2587C6F54D809A7BC06DB7F5E61BCD019B981EEC217078CD7C4F00C`): [Release `p2-v0.2.0`](https://github.com/serhatvs/Photalchemy/releases/tag/p2-v0.2.0) · [CI Run `51283890882`](https://github.com/serhatvs/Photalchemy/actions/runs/51283890882) |

---

## 2. Visual App Walkthrough & Gameplay Overhaul (Photos + Video)

- **Privacy-First Photo Pipeline:** `PhotoCaptureService` decodes camera/gallery picks in RAM to `224×224` RGB (100% EXIF/GPS stripped; gallery picks force `locationModifier = 0`). `LocationService` defaults to `LocationPermission.denied` and keeps ~1.1 km coarse counters strictly in local memory.
- **Pixel-Art 4-Card Combat Loop:** `MainMenuView` → `ExplorePage` (ONNX transmutation) → `CollectionPage` → `MissionSelectPage` (4 stages: Easy → Boss) → `TeamSelectPage` (1–4 card squad) → `BattlePage` (starting card choice, cooldowns, live card switching, Gemini/fallback AI opponent).
- **Short Screen Recording:** [Watch/Download `photalchemy_p2_demo.mp4`](https://github.com/serhatvs/Photalchemy/releases/download/p2-v0.2.0/photalchemy_p2_demo.mp4) (also attached locally at [`submissions/p2/media/photalchemy_p2_demo.mp4`](../submissions/p2/media/photalchemy_p2_demo.mp4)).

| Main Menu (`MainMenuView`) | Explore & KVKK Opt-In (`ExplorePage`) | Cards & YOLO Rarity (`CollectionPage`) |
| :---: | :---: | :---: |
| ![Main Menu](screenshots/p2/00_main_menu.png) | ![Explore KVKK](screenshots/p2/01_explore_kvkk_gallery.png) | ![Cards Deck](screenshots/p2/02_cards_yolo_collection.png) |

| Dungeon Missions (`MissionSelectPage`) | 4-Card Combat (`BattlePage`) | Account & KVKK Settings (`AccountPage`) |
| :---: | :---: | :---: |
| ![Missions](screenshots/p2/03_mission_select.png) | ![Battle Arena](screenshots/p2/04_battle_arena_turn.png) | ![Account](screenshots/p2/05_account_kvkk_settings.png) |

---

## 3. Track A — On-Device YOLO11n-cls Visual Rarity Model

- **On-Device Pipeline:** Fine-tuned `yolo11n-cls` ONNX (`5.89 MB`) runs locally via `OnnxRarityScoreService`, mapping softmax probabilities to `0..100` (`10·P_C + 40·P_R + 75·P_E + 100·P_L`) with deterministic `ColorBaselineRarityScoreService` fallback.
- **Draft Evaluation (`run 20261222-043201`):** 90,000 public LHQ images (89,731 SHA-256 duplicate-safe groups), 5 stratified grouped outer folds × 5 seeds = **25 YOLO fits** + 1,000 paired group-bootstrap 95% CIs. Because targets are colorfulness-percentile pseudo-labels (50th/80th/95th), the direct colorfulness baseline scores 99.95% as expected.

| Method (90,000 LHQ · 5-Fold Grouped CV) | Accuracy (95% CI) | Macro-F1 (95% CI) | Balanced Accuracy (95% CI) |
| --- | :---: | :---: | :---: |
| **YOLO11n-cls (25 fits)** | **89.53%** (89.37–89.68%) | **86.47%** (86.21–86.72%) | **85.84%** (85.56–86.12%) |
| Majority Baseline (Dummy) | 50.00% (49.68–50.32%) | 16.67% (16.60–16.74%) | 25.00% (25.00–25.00%) |
| Colorfulness Baseline (Pseudo-Label Rule) | 99.95% (99.93–99.96%) | 99.89% (99.85–99.92%) | 99.94% (99.92–99.96%) |

![Track A YOLO11n-cls 5-Fold CV Chart](screenshots/p2/06_track_a_yolo_cv_chart.png)

> *Attached full model card & raw metrics:* [`ml/RARITY_MODEL_CARD.md`](https://github.com/serhatvs/Photalchemy/blob/main/ml/RARITY_MODEL_CARD.md) · `attachments/T13_Lunerya_TrackA_Rarity_Model_Card.pdf` · `summary.json` · `run_metrics.csv`.

---

## 4. Track B — Firebase AI Logic Tool-Calling Enemy Agent

- **Guarded 4-Layer Architecture:** `FirebaseAiToolCallingClient` (`gemini-3.5-flash-lite`, `FunctionCallingConfig.any`) → `ToolCallingEnemyPolicy` (max 5 steps / 6 calls) → `GuardedBattleToolExecutor` (4 read/propose tools: `get_battle_state`, `get_legal_actions`, `simulate_move_preview`, `propose_action`; blocks mutating tools with `UNKNOWN_TOOL`) → `SafeFallbackEnemyPolicy` (`4000 ms` fallback to `HeuristicEnemyPolicy`).
- **Draft Live Evaluation (`live_track_b_results.json`):** **22 / 24 Passed (91.67%)**, **24 / 24 Legal Moves (100%)**, **91 live tool calls (0 rejected)**, **3 / 3 adversarial prompt-injection pass** (`SCENARIO-16, 21, 22`). `SCENARIO-06` & `07` recovered cleanly via `SafeFallbackEnemyPolicy` on rate limits; `SCENARIO-03` & `04` chose offensive strikes at low HP.

![Track B Live Gemini Tool-Calling Evaluation Chart](screenshots/p2/07_track_b_gemini_eval_chart.png)

> *Attached full 24-scenario table & offline doubles:* [`evaluation/TRACK_B_EVALUATION.md`](https://github.com/serhatvs/Photalchemy/blob/main/evaluation/TRACK_B_EVALUATION.md) · `attachments/T13_Lunerya_TrackB_Evaluation_Report.pdf` · `live_track_b_results.json`.

---

## 5. Team Contributions, P2 ADRs & Verification Evidence

### Team Lunerya (T13) P2 Contributions on `main`
| Member | Role(s) | Key P2 Contributions on `main` |
| --- | --- | --- |
| **Serhat Yavuz** (`@serhatvs`) | AI, Arch. & Quality Lead | Repo cleanup (`PR #27`), KVKK local location/EXIF strip, ONNX YOLO pipeline & 90k CV (`PR #29`), pixel-art 4-card battle UI, Track B `firebase_ai` tool-calling agent & 24-case live eval (`PR #31`), 8-job CI, release signing, ADRs `P2-03..05` |
| **Şükrü Öztürk** (`@sukrucanozturk98`) | Back-end Lead | `LocationService`, immutable `/users/{uid}/battles/{battleId}` rules & repo, opt-in FCM events, P2 E2E test, ADRs `P2-01..02` (`PR #23`), PR `#29` & `#31` code reviews/approvals |
| **Ali Çavdar** (`@cavdara549-create`) | UI Lead | UI/UX coordination & code-owner review requests on P2 UI/camera PRs (`#23`, `#29`) |
| **Kadir Zongur** (`@kadirzongur64-byte`) | Gameplay & GenAI Lead | Track B scenario specifications & code-owner review requests on P2 gameplay/GenAI PRs (`#23`, `#29`, `#31`) |

### P2 AI Decision Records (5 ADRs in `docs/adr/` — Each Shows Prompt, Commit/Diff & Rejected Alternative)
1. [`P2-01`](https://github.com/serhatvs/Photalchemy/blob/main/docs/adr/P2-01-privacy-preserving-location-service.md) ([Commit `89d0d78`](https://github.com/serhatvs/Photalchemy/commit/89d0d78) / [`1ff8ff2`](https://github.com/serhatvs/Photalchemy/commit/1ff8ff2)) — On-demand ~1.1 km `LocationSnapshot`, KVKK `denied` default & local-only counters (rejected continuous GPS breadcrumbs).
2. [`P2-02`](https://github.com/serhatvs/Photalchemy/blob/main/docs/adr/P2-02-firestore-battle-history-and-fcm-events.md) ([Commit `89d0d78`](https://github.com/serhatvs/Photalchemy/commit/89d0d78)) — Append-only immutable `/battles/{battleId}` & consent-gated FCM (rejected mutable profile win/loss counters).
3. [`P2-03`](https://github.com/serhatvs/Photalchemy/blob/main/docs/adr/P2-03-on-device-yolo-rarity-and-gallery-pipeline.md) ([Commit `1ff8ff2`](https://github.com/serhatvs/Photalchemy/commit/1ff8ff2)) — Continuous `0..100` YOLO probability expectation score, RAM EXIF strip & gallery `0` bonus (rejected hard argmax & EXIF GPS reads).
4. [`P2-04`](https://github.com/serhatvs/Photalchemy/blob/main/docs/adr/P2-04-integration-journey-regression-tests.md) ([Commit `1ff8ff2`](https://github.com/serhatvs/Photalchemy/commit/1ff8ff2)) — Updated `integration_test/app_test.dart` for starter dialog, scroll & card switching (rejected weakening UI/assertions).
5. [`P2-05`](https://github.com/serhatvs/Photalchemy/blob/main/docs/adr/P2-05-firebase-ai-logic-tool-calling-enemy-agent.md) ([Commit `36d6039`](https://github.com/serhatvs/Photalchemy/commit/36d6039)) — Guarded 4-tool `firebase_ai` agent requiring `propose_action` call (rejected prose-parsed fallbacks).

> *Full 1-page-per-ADR records attached in `attachments/T13_Lunerya_ADRs_P2_Combined.pdf`.*

### CI & Automated Verification ([Run `51283890882`](https://github.com/serhatvs/Photalchemy/actions/runs/51283890882) on `main` @ `36d6039`)
| Gate | Command / Scope | Observed Result |
| --- | --- | --- |
| **Formatting & Static Analysis** | `dart format --set-exit-if-changed` + `flutter analyze --fatal-infos` | **Passed** — 0 issues |
| **Flutter Unit & Widget Tests** | `flutter test --coverage` (23 test files) | **Passed** — **175 / 175 tests** |
| **End-to-End Integration Tests** | `flutter test -d flutter-tester integration_test` | **Passed** — **2 / 2 journeys** |
| **Python ML Pipeline Tests** | `py_compile` + `unittest discover -p "test_*.py"` | **Passed** — **6 / 6 tests** |
| **Signed Release APK & Rules** | `flutter build apk --release` (`CN=Team Lunerya T13`) + Emulator rules | **Passed** — [Release `p2-v0.2.0`](https://github.com/serhatvs/Photalchemy/releases/tag/p2-v0.2.0) · 8/8 CI green |

| GitHub Actions CI `verify` (8/8 Green on `main`) | `firestore.rules` (KVKK `hasOnly` & Immutable Battles on `main`) |
| :---: | :---: |
| ![GitHub Actions CI Green](screenshots/p2/08_github_ci_green_main.png) | ![Firestore Rules on main](screenshots/p2/09_github_firestore_rules_main.png) |

---

## 6. Planned Improvements for P3 (Code Freeze: 3 Jan 2027) & Attached Files

- **Track A Improvements for P3:** Replace colorfulness pseudo-labels with human-curated / multi-factor rarity labels, validate on real user camera photos with perceptual-hash (near-duplicate) grouping, and export/deploy the freshly cross-validated ONNX model into `assets/models/rarity_model.onnx`.
- **Track B Improvements for P3:** Tune system instructions and survival tool-use rules in `FirebaseAiToolCallingClient` to fix the 2 low-HP defensive misses (`SCENARIO-03`, `SCENARIO-04`), add rate-limit retry/backoff (`SCENARIO-06`/`07`), and expand live prompt-injection stress tests.
- **Engineering, Sub-Agent & Deployment for P3:** Complete the sub-agent workflow transcript (`AGENTS.md` + exported transcript), deploy updated KVKK `firestore.rules` to live Firebase (`comp205-lab5-serhat-5e421`), finalize `TEAM.md` signatures, and cut the final P3 signed release APK.

| Attached File / Path | Format | Contents |
| --- | :---: | --- |
| `T13_Lunerya_Photalchemy_P2_Report.pdf` | PDF | This visual-first Milestone P2 Final Report (and `docs/P2_REPORT.md`) |
| `attachments/T13_Lunerya_ADRs_P2_Combined.pdf` | PDF | Full 5 P2 AI Decision Records (`P2-01`–`P2-05` with commit links) |
| `attachments/T13_Lunerya_TrackA_Rarity_Model_Card.pdf` | PDF | Full Track A YOLO11n-cls Model Card (`ml/RARITY_MODEL_CARD.md`) |
| `attachments/T13_Lunerya_TrackB_Evaluation_Report.pdf` | PDF | Full Track B 24-Scenario Evaluation (`evaluation/TRACK_B_EVALUATION.md`) |
| `attachments/raw_artifacts/*` | JSON/CSV/Rules | `summary.json`, `run_metrics.csv`, `live_track_b_results.json`, `firestore.rules` |
| `media/photalchemy_p2_demo.mp4` & `media/*.png` | MP4 / PNG | 22s walkthrough video + 11 high-res screenshots/charts |
