# P2-04: End-to-End Journeys Follow Battle and Scroll Interactions

- **Milestone:** P2 · **Date:** 2026-12-22 · **Author:** Serhat Yavuz (@serhatvs)
- **Related PR / Commit:** [PR #29 (`1ff8ff2`)](https://github.com/serhatvs/Photalchemy/commit/1ff8ff2)

## Context

The GitHub Actions integration job failed in both end-to-end journeys. The P1 journey expected `Turn 1` immediately after confirming the team, but the app intentionally presents a starting-character dialog first. The P2 journey attempted to tap the capture action while it was outside the hittable viewport.

## Prompt

> "Fix the failing GitHub Actions job. Analyze the Actions logs, identify the root cause of the failure, and implement a fix."

## Accepted suggestion and resulting change

Updated `integration_test/app_test.dart` to choose the first offered starting character in both battle journeys, scroll the keyed capture control into view before repeated captures, and use an available skill or switch to a living card during the P2 battle. The tests now follow the existing app flow and keep the encounter progressing after the active card is defeated.

## Rejected suggestion

Changing the battle UI to skip its starting-character choice or removing the failing integration assertions was rejected. Both would conceal a test-driver mismatch by weakening or changing intended product behavior.

## Verification

The Actions log identified the missing `CHOOSE STARTING CHARACTER` interaction before the `Turn 1` assertion and a missed hit test on the capture control during the repeated-capture loop. After those fixes, P1 passed and P2 exposed that the journey kept tapping a defeated active card; the test now switches to a living teammate when no skill is available. GitHub Actions run [50985441903](https://github.com/serhatvs/Photalchemy/actions/runs/50985441903) passed formatting, analysis, unit/widget tests, and both integration journeys.
