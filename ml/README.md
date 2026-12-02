# Track A — Own-Trained Models (On-Device YOLO Rarity Scorer & Competitive Battle Policy)

**Owner:** Serhat Yavuz, collaborating with Kadir on battle rules/simulation and Ali/Şükrü on mobile card transmutation.

Track A comprises two own-trained components:
1. **On-Device Visual Card Rarity Scorer (`yolo11n-cls` → `assets/models/rarity_model.onnx`):** Fine-tuned image classifier outputting a continuous `0..100` visual rarity score (`RarityScoreMath`), composed with local-only exploration modifiers (`RarityPolicy`), while card archetype (`attack/defense/stun/reflect`) remains deterministic (`CardGenerator`).
2. **Competitive Battle Action-Scoring Policy (Issue #25):** Strategic enemy policy trained on simulated `BattleEngine` trajectories to select legal actions and defeat the player.

Read:
- [Competitive opponent training/evaluation plan](TRACK_A_PLAN.md)
- [Synthetic battle-decision manifest schema](dataset_manifest_schema.csv)
- [Model card template](MODEL_CARD_TEMPLATE.md)

The model needs reproducible simulated battles, independent baselines, grouped validation, win-rate metrics with uncertainty, a model card and honest failure analysis. `BattleEngine`, `SyntheticMatchDatasetGenerator`, and deterministic baselines (`RandomEnemyPolicy`, `HeuristicEnemyPolicy`) are implemented on `main`; full P2 simulation dataset generation, trained policy weights, grouped 5-fold validation, and measured held-out win rates are tracked in Issue #25.

Do not commit private player data, photo datasets, credentials or large generated datasets.
