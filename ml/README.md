# Track A — Own-Trained YOLO Rarity Classifier

**Owner:** Serhat Yavuz. The selected Track A model is an on-device YOLO11n-cls
classifier for four card-image labels: Common, Rare, Epic, and Legendary. Its
training data currently uses public LHQ landscape images with colorfulness-based
pseudo-labels; metrics therefore measure agreement with that rule, not
human-verified rarity.

The app loads `assets/models/rarity_model.onnx` through
`OnnxRarityScoreService`; a deterministic color score is used if ONNX inference
is unavailable. The classifier is not a battle-action policy.

Evaluation:
- [Grouped cross-validation plan and implementation](TRACK_A_PLAN.md)
- [Rarity classifier model card](RARITY_MODEL_CARD.md)
- [`evaluate_rarity_model.py`](../evaluate_rarity_model.py)
- [`train_rarity_model.py`](../train_rarity_model.py)

The evaluation uses grouped five-fold splits, at least five training seeds,
majority and training-fold colorfulness baselines, and paired group-bootstrap
confidence intervals. Preserve result artifacts under `ml/rarity-evaluation/`;
do not commit raw datasets, credentials, or private player data.

Training summaries record the pretrained base-weight filename actually loaded.
Evaluation summaries record that filename for every fold/seed fit, including
any YOLOv8 fallback when YOLO11 weights cannot be loaded.
