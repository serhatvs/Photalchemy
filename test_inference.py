#!/usr/bin/env python3
"""Smoke-test the trained rarity classifier on five random validation images.

For every image the four class probabilities are converted into a continuous
0-100 rarity score:

    Score = P_Common*10 + P_Rare*40 + P_Epic*75 + P_Legendary*100

Training metrics are read from ``training_summary.json`` produced by
``train_rarity_model.py``.
"""

from __future__ import annotations

import argparse
import json
import random
from pathlib import Path

from ultralytics import YOLO

ROOT = Path(__file__).resolve().parent
DEFAULT_DATA = ROOT / "yolo_dataset"
DEFAULT_SUMMARY = ROOT / "training_summary.json"

CLASS_WEIGHTS = {
    "Common": 10.0,
    "Rare": 40.0,
    "Epic": 75.0,
    "Legendary": 100.0,
}


def collect_val_images(data: Path, count: int, seed: int) -> list[Path]:
    val_dir = data / "val"
    if not val_dir.is_dir():
        raise FileNotFoundError(f"Missing validation folder: {val_dir}")
    images = sorted(p for p in val_dir.rglob("*.jpg") if p.is_file())
    if len(images) < count:
        raise ValueError(f"Validation set has only {len(images)} images; need {count}")
    return random.Random(seed).sample(images, count)


def rarity_score(probabilities: dict[str, float]) -> float:
    return sum(probabilities.get(name, 0.0) * weight for name, weight in CLASS_WEIGHTS.items())


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, default=DEFAULT_DATA)
    parser.add_argument(
        "--checkpoint",
        type=Path,
        default=None,
        help="best.pt path (default: checkpoint recorded in training_summary.json)",
    )
    parser.add_argument("--summary", type=Path, default=DEFAULT_SUMMARY)
    parser.add_argument("--count", type=int, default=5)
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()

    summary = {}
    if args.summary.is_file():
        summary = json.loads(args.summary.read_text(encoding="utf-8"))
    checkpoint = args.checkpoint or Path(
        summary.get("checkpoint", ROOT / "runs" / "classify" / "train" / "weights" / "best.pt")
    )
    if not checkpoint.is_file():
        print(f"ERROR: checkpoint not found: {checkpoint}")
        return 1

    try:
        images = collect_val_images(args.data, args.count, args.seed)
        model = YOLO(str(checkpoint))
        class_names = {int(index): str(name) for index, name in model.names.items()}
        print(f"Model classes: {list(class_names.values())}")
        print(f"\n=== Inference on {len(images)} random validation images ===\n")

        scores = []
        for image in images:
            result = model(str(image), verbose=False)[0]
            vector = result.probs.data.cpu().numpy()
            probabilities = {
                class_names[index]: float(vector[index]) for index in class_names
            }
            score = rarity_score(probabilities)
            scores.append(score)

            print(f"  {image.name}  (true: {image.parent.name})")
            distribution = "  ".join(
                f"{name}={probabilities.get(name, 0.0):.4f}" for name in CLASS_WEIGHTS
            )
            print(f"    {distribution}")
            print(f"    rarity_score = {score:.2f} / 100\n")

        print(f"  Mean rarity score: {sum(scores) / len(scores):.2f} / 100")
    except Exception as exc:
        print(f"ERROR: {exc}")
        return 1

    print("\n=== Training summary ===")
    if summary:
        print(f"  Top-1 accuracy : {summary.get('top1')}")
        print(f"  Validation loss: {summary.get('val_loss')}")
        print(f"  ONNX path      : {summary.get('onnx_path')}")
    else:
        print(f"  No summary file found at {args.summary}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
