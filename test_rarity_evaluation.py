import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import numpy as np
import pandas as pd

import prepare_yolo_data
import train_rarity_model
from evaluate_rarity_model import (
    colorfulness_baseline,
    fingerprint_groups,
    grouped_bootstrap,
    select_training_subset,
)


class RarityEvaluationTests(unittest.TestCase):
    def test_exact_duplicate_images_share_a_group(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            images = root / "images"
            images.mkdir()
            (images / "a.jpg").write_bytes(b"same")
            (images / "b.jpg").write_bytes(b"same")
            (images / "c.jpg").write_bytes(b"different")
            metadata = pd.DataFrame(
                {"filename": ["a.jpg", "b.jpg", "c.jpg"]}
            )

            grouped, count = fingerprint_groups(
                metadata,
                images,
                root / "cache" / "groups.csv",
            )

            self.assertEqual(count, 2)
            self.assertEqual(grouped.loc[0, "group_id"], grouped.loc[1, "group_id"])
            self.assertNotEqual(grouped.loc[0, "group_id"], grouped.loc[2, "group_id"])

    def test_colorfulness_rule_uses_training_fold_quantiles(self):
        predictions = colorfulness_baseline(
            np.arange(100, dtype=float),
            np.array([0, 50, 80, 95], dtype=float),
        )
        self.assertEqual(
            predictions.tolist(),
            ["Common", "Rare", "Epic", "Legendary"],
        )

    def test_training_subset_is_grouped_and_stratified(self):
        labels = ["Common", "Rare", "Epic", "Legendary"] * 100
        metadata = pd.DataFrame(
            {
                "rarity": labels,
                "group_id": [f"group-{index}" for index in range(len(labels))],
            }
        )

        selected = select_training_subset(
            metadata,
            np.arange(len(metadata)),
            fraction=0.1,
            seed=23,
        )
        selected_labels = metadata.iloc[selected]["rarity"].value_counts()

        self.assertEqual(len(selected), 40)
        self.assertEqual(set(selected_labels.index), set(("Common", "Rare", "Epic", "Legendary")))
        self.assertEqual(len(set(metadata.iloc[selected]["group_id"])), len(selected))

    def test_group_bootstrap_is_reproducible_and_returns_all_methods(self):
        predictions = {
            1: {
                "groups": np.array(["a", "b", "c", "d"]),
                "truth": np.array(["Common", "Rare", "Epic", "Legendary"]),
                "yolo": {
                    17: np.array(["Common", "Common", "Epic", "Legendary"]),
                    29: np.array(["Common", "Rare", "Epic", "Legendary"]),
                },
                "majority": np.array(["Common"] * 4),
                "colorfulness": np.array(
                    ["Common", "Rare", "Epic", "Legendary"]
                ),
            }
        }

        first = grouped_bootstrap(predictions, bootstrap_samples=20, seed=7)
        second = grouped_bootstrap(predictions, bootstrap_samples=20, seed=7)

        self.assertEqual(first, second)
        self.assertEqual(
            set(first),
            {"yolo", "majority", "colorfulness"},
        )
        self.assertIn("accuracy", first["yolo"])

    def test_prepare_yolo_data_fails_fast_when_source_image_is_missing(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            images = root / "images"
            images.mkdir()
            for filename in ("c.jpg", "r.jpg", "e.jpg"):
                (images / filename).write_bytes(b"img")

            metadata_path = root / "metadata.csv"
            pd.DataFrame(
                {
                    "filename": ["c.jpg", "r.jpg", "e.jpg", "missing.jpg"],
                    "rarity": ["Common", "Rare", "Epic", "Legendary"],
                }
            ).to_csv(metadata_path, index=False)

            with self.assertRaises(FileNotFoundError) as context:
                prepare_yolo_data.prepare(
                    metadata_path, images, root / "yolo_dataset"
                )

            self.assertIn("required source images are missing", str(context.exception))

    def test_train_rarity_model_returns_actual_fallback_base_weights(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            data_dir = root / "data"
            data_dir.mkdir()
            project_dir = root / "runs"

            class _FakeModel:
                def train(self, **kwargs):
                    weights_dir = (
                        Path(kwargs["project"]) / kwargs["name"] / "weights"
                    )
                    weights_dir.mkdir(parents=True, exist_ok=True)
                    (weights_dir / "best.pt").write_bytes(b"pt")

            loaded_checkpoints = []

            def _fake_yolo(path):
                loaded_checkpoints.append(path)
                return _FakeModel()

            with (
                patch.object(
                    train_rarity_model,
                    "load_model",
                    return_value=(_FakeModel(), "yolov8n-cls.pt"),
                ),
                patch.object(train_rarity_model, "YOLO", side_effect=_fake_yolo),
            ):
                _, best_pt, base_weights = train_rarity_model.train(
                    data=data_dir,
                    epochs=1,
                    imgsz=224,
                    batch=8,
                    patience=1,
                    seed=7,
                    project=project_dir,
                    name="fallback-run",
                )

            self.assertEqual(base_weights, "yolov8n-cls.pt")
            self.assertTrue(best_pt.is_file())
            self.assertEqual(loaded_checkpoints, [str(best_pt)])


if __name__ == "__main__":
    unittest.main()
