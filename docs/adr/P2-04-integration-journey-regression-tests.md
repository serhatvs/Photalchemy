# P2-04: End-to-End Journeys Follow Battle and Scroll Interactions

## Context

The GitHub Actions integration job failed in both end-to-end journeys. The P1 journey expected `Turn 1` immediately after confirming the team, but the app intentionally presents a starting-character dialog first. The P2 journey attempted to tap the capture action while it was outside the hittable viewport.

## Prompt

> "Fix the failing GitHub Actions job. Analyze the Actions logs, identify the root cause of the failure, and implement a fix."

## Accepted suggestion and resulting change

Updated `integration_test/app_test.dart` to choose the first offered starting character in both battle journeys and to scroll the keyed capture control into view before repeated captures. The tests now follow the existing app flow and interact with the intended visible control.

## Rejected suggestion

Changing the battle UI to skip its starting-character choice or removing the failing integration assertions was rejected. Both would conceal a test-driver mismatch by weakening or changing intended product behavior.

## Verification

The Actions log identified the missing `CHOOSE STARTING CHARACTER` interaction before the `Turn 1` assertion and a missed hit test on the capture control during the repeated-capture loop. Local Flutter execution was unavailable in this environment; the updated integration test should be verified with `flutter test -d flutter-tester integration_test`.
