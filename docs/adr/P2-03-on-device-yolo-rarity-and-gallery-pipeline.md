# ADR: On-Device YOLO11n-cls Mathematical Rarity Scoring, Gallery EXIF Stripping, and Local-Only Location Composition
- Milestone: P2
- Date: 2026-12-02
- Author: Serhat Yavuz (@serhatvs)
- Related issue / PR / commit: Issue #28 · [PR #29 (`1ff8ff2`)](https://github.com/serhatvs/Photalchemy/commit/1ff8ff2)

## Goal and prompt
Integrate the team's fine-tuned `yolo11n-cls` card-rarity model (`assets/models/rarity_model.onnx`) alongside live camera and gallery photo selection while enforcing two strict invariants:
1. **Composable Rarity Without Schema Breakage or Crushing Location:** Map the 4 YOLO class probabilities (`Common, Epic, Legendary, Rare`) onto a continuous `0..100` mathematical visual score so local exploration bonuses and anti-farming decay compose algebraically and cut cleanly into Firestore's `common / uncommon / rare / epic` schema, while keeping `CardType` (`attack / defense / stun / reflect`) strictly color-driven.
2. **Strict KVKK & Gallery Anti-Cheat:** Strip 100% of EXIF/GPS metadata in RAM on decode, remove all location/cell fields from Cloud Firestore (`!('cellCaptureCounts' in data)`), default location to `denied` (explicit opt-in), and bypass location completely (`locationModifier = 0`) when a photo is selected from the gallery.

Prompt to AI:
> "How should we combine our fine-tuned YOLO11n-cls ONNX rarity classifier (`Common, Rare, Epic, Legendary`) with the exploration location system and gallery photo picker without breaking `firestore.rules` (`common, uncommon, rare, epic`), overwriting location rules, or leaking user location/EXIF data under KVKK?"

## Accepted suggestion and resulting change
Implemented `RarityScoreService` / `OnnxRarityScoreService`, `PhotoDecoder` / `DevicePhotoCaptureService`, mathematical `RarityPolicy.evaluateScore`, and updated `firestore.rules`:
- **Mathematical `0..100` Rarity Score (`RarityScoreMath`):** Converts Ultralytics alphabetical output `{0: Common, 1: Epic, 2: Legendary, 3: Rare}` into `visualScore = 10*P_Common + 40*P_Rare + 75*P_Epic + 100*P_Legendary`, then applies local exploration bonus (`+0..+15`) or anti-farming decay (`< 30`) before thresholding into `common (<30)`, `uncommon (30..55)`, `rare (55..80)`, and `epic (>=80)`.
- **Gallery Isolation & EXIF Sanitization (`PhotoDecoder`):** Decodes camera/gallery images in RAM to raw `224x224` RGB bytes (discarding EXIF/GPS headers). Gallery picks set `isFromGallery: true`, skipping GPS queries, bonuses, and cell counters.
- **Zero-Cloud Location Enforcement:** Removed `cellCaptureCounts` from `UserProfile` and blocked location keys in `firestore.rules`.

## Rejected AI suggestion
The AI initially suggested storing salted/hashed ~1.1 km location cell counters in Cloud Firestore `/users/{userId}` and mapping YOLO's `argmax` class directly onto `GameCard.rarity` (adding `legendary` to `CardRarity` and reading photo EXIF GPS coordinates for gallery uploads).

**Why rejected:**
1. **KVKK & Privacy Risk:** Reading embedded EXIF GPS from personal gallery photos or persisting user-linked neighborhood visit maps in overseas cloud storage violates data minimization when local in-app state suffices.
2. **Hard `argmax` Destroys Location Mechanics & Schema Compatibility:** Hard class assignment either ignores exploration bonuses/decay or breaks existing immutable card documents in `firestore.rules`, whereas a `0..100` expectation score composes smoothly with location modifiers.

## Verification
- `flutter analyze` -> `No issues found!`
- `flutter test` -> verified mathematical `0..100` YOLO probability mapping, NCHW tensor layout, EXIF-stripping decode, gallery `0.0` location modifier, KVKK opt-in default, and negative Firestore rule rejection of `cellCaptureCounts`.
