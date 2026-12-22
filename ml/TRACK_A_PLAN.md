# Track A — YOLO Rarity Classifier Evaluation

**Selected model:** fine-tuned YOLO11n-cls image classifier, exported to
`assets/models/rarity_model.onnx` and run on-device through
`OnnxRarityScoreService`. Battle actions remain governed by the battle engine
and its separate enemy policies.

## Task and labels

The classifier predicts Common, Rare, Epic, or Legendary from a card image.
Current labels are assigned from global colorfulness percentiles (50th, 80th,
and 95th) by `fetch_dataset.py`; they are pseudo-labels, not human-verified
rarity judgments. Consequently, evaluation establishes agreement with that
labeling rule only. A high score is not evidence that the model recognizes
semantic or collectible rarity.

The current corpus contains 90,000 public LHQ landscape images. This differs
from the in-app card artwork and user-captured inputs, so transfer to real game
cards remains unverified. No user images or private player data are used.

## Evaluation protocol

`evaluate_rarity_model.py` applies the following reproducible protocol:

- Five stratified outer folds, grouping byte-identical images by SHA-256 so
  exact duplicates cannot cross train/test boundaries.
- A grouped 10% validation split from each outer training fold; to keep the
  25-fit experiment tractable, train on a deterministic, stratified 10% group
  subset of the remaining training data and evaluate on each complete test fold.
- At least five distinct training seeds per fold.
- Majority-class and colorfulness-threshold baselines, with thresholds learned
  from each training fold only.
- Accuracy, macro-F1, and balanced accuracy.
- 1,000 paired bootstrap resamples of test image groups within each fold,
  yielding 95% confidence intervals for the classifier and both baselines.

This run uses a 10-epoch cap at 224 px and five seeds per fold. Record the
actual epoch budget, selected training fraction, and all seeds; do not compare
runs with different budgets or sample sizes as though they were identical.

## Reporting and limitations

Save results under `ml/rarity-evaluation/<run-id>/`. The generated
`summary.json` records dataset hash, class counts, grouping, seeds, model
configuration, library versions, mean metrics, and bootstrap intervals;
`run_metrics.csv` retains fold/seed-level results. The model card in
[`RARITY_MODEL_CARD.md`](RARITY_MODEL_CARD.md) must be updated from a completed
run, not from the legacy single-split score.

Exact-byte hashing will not catch resized or recompressed near-duplicates.
Colorfulness-derived labels may make the colorfulness baseline competitive or
better; that is a meaningful result, not a reason to reinterpret the labels.
The app's deterministic fallback is not YOLO inference and must be described
separately.
