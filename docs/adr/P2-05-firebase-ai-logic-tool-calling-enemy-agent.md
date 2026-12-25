# P2-05: Firebase AI Logic Tool-Calling Enemy Agent and Guarded Battle Tools

**Date:** 2026-12-22  
**Author:** Serhat Yavuz (implementing Track B agent integration)  
**Milestone:** P2  
**Related PR / Commit:** Issue #30 · [PR #31 (`36d6039`)](https://github.com/serhatvs/Photalchemy/commit/36d6039)  
**Tool and model used:** Antigravity CLI + Gemini 2.5 Pro / Neon

## Context
Photalchemy's battle engine and `EnemyPolicy` / `SafeFallbackEnemyPolicy` contracts existed from P1, and `PredefinedScenarios.all20` provided a 20-case harness, but no actual generative tool-calling enemy agent or battle tool schema existed. We needed to implement Track B using Firebase AI Logic (`firebase_ai`) with guarded tools, prompt-injection protection, offline/timeout fallback, and a 20+ case evaluation suite without exposing API keys in Git or breaking headless CI.

## Prompt
```text
Implement Track B with Firebase AI Logic: guarded battle tools, ToolCallingEnemyPolicy, FirebaseAiToolCallingClient wired into main.dart with SafeFallbackEnemyPolicy, and a 20+ case evaluation suite with expected-vs-actual logging.
```

## Result
- Added `firebase_ai: ^5.3.0` in `pubspec.yaml` and implemented `FirebaseAiToolCallingClient` in `lib/features/battle/data/firebase_ai_enemy_client.dart` using `FunctionDeclaration`, `Schema`, `ToolConfig(functionCallingConfig: FunctionCallingConfig.any(...))`, and `ChatSession`.
- Created `GuardedBattleToolExecutor` (`lib/features/battle/domain/battle_tools.dart`) exposing four read-only/proposal tools (`get_battle_state`, `get_legal_actions`, `simulate_move_preview`, `propose_action`) with strict tool whitelisting, `maxToolCalls` budgeting, and `validateEnemyAction` checks.
- Implemented `ToolCallingEnemyPolicy` (`lib/features/battle/domain/tool_calling_enemy_policy.dart`), wired it in `lib/main.dart` inside `SafeFallbackEnemyPolicy` (`timeout: 4000 ms`, `HeuristicEnemyPolicy` fallback), expanded `PredefinedScenarios.trackBAll` to 24 cases with `EvaluationReport.toJson()` / `toMarkdownTable()`, and documented results in `evaluation/TRACK_B_EVALUATION.md`.

## Rejected suggestion(s)
Rejected letting `ToolCallingEnemyPolicy` fall back to parsing action IDs from free-form assistant text (`response.text`) when the model fails to emit a tool call. Parsing prose weakens tool-schema guarantees and introduces ambiguity if multiple action IDs are mentioned in reasoning text; requiring an accepted `propose_action` tool call (with `FunctionCallingConfig.any` and `SafeFallbackEnemyPolicy` recovery) is stricter and easier to audit.

## Verification
Verified with `dart format`, `flutter analyze` (`No issues found!`), `flutter test`, `flutter test -d flutter-tester integration_test`, and `python -m unittest` across `test/features/battle/domain/battle_tools_test.dart`, `test/features/battle/domain/tool_calling_enemy_policy_test.dart`, `test/features/battle/data/firebase_ai_enemy_client_test.dart`, and `test/features/battle/domain/battle_scenario_test.dart`. Additionally ran the live gated benchmark (`integration_test/live_track_b_eval.dart`) against `gemini-3.5-flash-lite` on `emulator-5554`: `24/24` legal moves (`100%` legal rate), `22/24` passed (`91.67%` pass rate; `SCENARIO-03` and `SCENARIO-04` picked offensive attacks at low HP), `91` real Gemini tool calls (`0` rejected), and `2` rate-limit fallbacks (`SCENARIO-06`, `SCENARIO-07`) recovered cleanly via `SafeFallbackEnemyPolicy` (logged in `evaluation/live_track_b_results.json`).

## What I learned
Separating `ToolCallingModelClient` (domain) from `FirebaseAiToolCallingClient` (data) lets `GuardedBattleToolExecutor`, prompt-injection tests, and the 24-case evaluation suite run deterministically in CI while still wiring real Gemini tool calling in `main.dart`.
