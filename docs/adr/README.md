# AI Decision Records (ADRs)

The COMP205 syllabus requires **three genuine ADRs with each of P1, P2 and P3**. Each should be **no more than one page** and contain: the AI prompt, the resulting change/diff, and at least one suggestion that was rejected with an explanation. Do not fabricate an AI interaction to fill a quota.

## Milestone P1 Records (Foundational Architecture & AI Policy)
1. [P1-01: Deterministic Color Feature Extraction Pipeline](P1-01-deterministic-color-pipeline.md) — Rejected pre-trained CV photo-scene classifier in favor of privacy-preserving offline statistical extraction.
2. [P1-02: Deterministic Pure-State Battle Engine](P1-02-deterministic-battle-engine.md) — Rejected asynchronous sequential initiative mutation in favor of simultaneous turn resolution and infinite reflection loop prevention.
3. [P1-03: SafeFallbackPolicy Wrapper and Runtime Action Whitelisting](P1-03-safe-fallback-policy.md) — Rejected direct engine mutation tool-calling in favor of decoupled observations, whitelisted action validation, and automated timeout fallbacks.

## Milestone P2 Records
1. [P2-01: Privacy-Preserving LocationService Abstraction and Multi-Cell Anti-Farming Controls](P2-01-privacy-preserving-location-service.md) — Rejected continuous fine-grained GPS breadcrumb streaming in favor of strict KVKK opt-in, local-only ~1.1 km `LocationSnapshot` reads, and zero cloud location persistence.
2. [P2-02: Immutable Firestore Battle History Subcollection and Event-Driven Opt-In FCM Alerts](P2-02-firestore-battle-history-and-fcm-events.md) — Rejected mutable profile win/loss counters and unsolicited background timers in favor of append-only `/users/{userId}/battles/{battleId}` records and consent-gated gameplay notifications.
3. [P2-03: On-Device YOLO11n-cls Mathematical Rarity Scoring, Gallery EXIF Stripping, and Local-Only Location Composition](P2-03-on-device-yolo-rarity-and-gallery-pipeline.md) — Rejected cloud cell hashes, gallery EXIF GPS extraction, and hard `argmax` class overrides in favor of a continuous `0..100` ONNX expectation score composed with local-only location modifiers.
4. [P2-04: End-to-End Journeys Follow Battle and Scroll Interactions](P2-04-integration-journey-regression-tests.md) — Rejected weakening CI assertions in favor of following the starting-character flow, keeping the capture action visible and switching away from defeated battle cards.
5. [P2-05: Firebase AI Logic Tool-Calling Enemy Agent and Guarded Battle Tools](P2-05-firebase-ai-logic-tool-calling-enemy-agent.md) — Rejected free-text action parsing in favor of a strict 4-tool whitelist (`GuardedBattleToolExecutor`), `FunctionCallingConfig.any`, and `SafeFallbackEnemyPolicy` recovery.

## Milestone P3 Records
*(Planned for P3 implementation)*

## Template (COMP 205 `ADR_TEMPLATE.md`)

```markdown
# ADR-NNN: <short title>

**Date:**  **Author:**  **Milestone:** P1 / P2 / P3
**Tool and model used:** (e.g., OpenCode + Muse Spark 1.3)

## Context
What were you trying to do? What was the problem? (2–4 sentences)

## Prompt
```
<the prompt you gave, shortened if long>
```

## Result
What did the AI produce? Link to the commit or paste the key part of the diff.

## Rejected suggestion(s) — at least one
What did the AI suggest that you did NOT accept, and why?

## Verification
How did you check that the accepted code is correct? (tests, manual test, review)

## What I learned
One or two sentences.
```
