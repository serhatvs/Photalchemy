# YOLO Rarity Classifier Model Card

## Status

Grouped evaluation completed on 2026-12-22 (run
`20261222-043201`). The table reports the cross-validation training recipe;
it is not a new evaluation or replacement of the currently deployed ONNX file.

## Model and intended use

This is a YOLO11n-cls image classifier fine-tuned to predict one of four
dataset rarity labels: Common, Rare, Epic, or Legendary. Its intended use is
to estimate visual rarity for cards in Photalchemy. The app runs the exported
ONNX model on-device through `OnnxRarityScoreService`; if ONNX inference is
unavailable, the app uses deterministic color scoring instead.

## Data and labels

The training corpus contains 90,000 public LHQ landscape images. Labels are
pseudo-labels assigned by global image-colorfulness percentiles (50th, 80th,
and 95th); they are not human-verified rarity judgments. Results therefore
measure agreement with this labeling rule, not semantic or collectible value.
The images are not representative of users' photographed cards, and no user
photos or private player data are used by this evaluation.
The dataset contains 45,000 Common, 27,000 Rare, 13,500 Epic, and 4,500
Legendary labels. Exact-byte hashing produced 89,731 groups.

## Evaluation protocol

- Five stratified outer folds grouped by exact image SHA-256, so byte-identical
  images cannot cross train/test boundaries.
- A grouped 10% validation split from each outer training fold for checkpoint
  selection.
- YOLO trains on a stratified, group-safe 10% subset of the remaining
  outer-training data (6,480 images per fold); each full 18,000-image outer
  test fold is evaluated.
- Five distinct training seeds per fold (25 YOLO fits in total).
- Training cap: 10 epochs, batch size 64, image size 224, pretrained
  `yolo11n-cls.pt` initialization.
- The scripts record the actual base-weight filename loaded in training and
  evaluation metadata; when YOLO11 weights are unavailable, the configured
  `yolov8n-cls.pt` fallback is recorded instead.
- Baselines: majority class and colorfulness thresholds fitted only on each
  fold's training subset.
- Metrics: accuracy, macro-F1, and four-class macro recall (reported as
  balanced accuracy).
- Uncertainty: 1,000 paired bootstrap resamples of test image groups within
  folds; each YOLO seed and baseline is evaluated on the same resampled groups.

## Results

Values are mean fold/seed metrics with paired group-bootstrap 95% confidence
intervals. Full fold/seed scores and protocol details are in
`ml/rarity-evaluation/20261222-043201/`.

| Method | Accuracy | Macro-F1 | Balanced accuracy |
| --- | --- | --- | --- |
| YOLO11n-cls | 89.53% (89.37–89.68%) | 86.47% (86.21–86.72%) | 85.84% (85.56–86.12%) |
| Majority baseline | 50.00% (49.68–50.32%) | 16.67% (16.60–16.74%) | 25.00% (25.00–25.00%) |
| Colorfulness baseline | 99.95% (99.93–99.96%) | 99.89% (99.85–99.92%) | 99.94% (99.92–99.96%) |

The colorfulness baseline substantially outperformed YOLO, as expected when
the pseudo-labels are defined by colorfulness. This evaluation does not show
that YOLO adds value over the rule used to assign its targets.

## Limitations and risks

- Because labels are generated from image colorfulness, the classifier may
  primarily learn color and may add little beyond the direct colorfulness
  baseline.
- Exact-byte grouping does not detect resized, recompressed, or otherwise
  near-duplicate images.
- Landscape photographs differ from the artwork and user-captured cards seen
  in the app; performance on those inputs is unmeasured.
- The app's deterministic fallback is not the trained YOLO model and should
  not be represented as model inference.
- Cross-validation evaluates fresh fine-tunes from the pretrained base under
  the documented 10-epoch/10%-training-data budget, not the exact deployed
  ONNX artifact. The deployed model was not replaced by this evaluation.
- This evaluation does not establish that the labels represent human
  perceptions of rarity or that the model improves gameplay.

## Reproducibility

The evaluation script records the metadata hash, fold split seed, training
seeds, sample counts, training configuration, library versions, fold-level
metrics, and confidence intervals in its result directory. Preserve that
directory and the evaluated dataset metadata when reporting results.
