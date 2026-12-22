#!/usr/bin/env python3
"""Train a YOLO-Classify model to predict Photalchemy card rarity.

Rarity is assigned from colourfulness in ``prepare_yolo_data.py``, so colour
augmentation would destroy the very signal the model has to learn. Only a
horizontal flip is enabled; HSV jitter, random erasing and auto-augment are
turned off. The best checkpoint is exported to ONNX for the game engine.
"""

from __future__ import annotations

import argparse
import json
import shutil
import time
from pathlib import Path

import torch
from torch import nn
from PIL import Image
from ultralytics import YOLO
from ultralytics.data.augment import classify_transforms

ROOT = Path(__file__).resolve().parent
DEFAULT_DATA = ROOT / "yolo_dataset"
DEFAULT_EXPORT = ROOT / "rarity_model.onnx"
SUMMARY_PATH = ROOT / "training_summary.json"
WEIGHT_CANDIDATES = ("yolo11n-cls.pt", "yolov8n-cls.pt")


def load_model() -> tuple[YOLO, str]:
    """Load the requested classification weights, falling back if unavailable."""
    errors = []
    for weights in WEIGHT_CANDIDATES:
        try:
            model = YOLO(weights)
            print(f"Loaded base model: {weights}")
            return model, weights
        except Exception as exc:
            message = f"{weights}: {type(exc).__name__}: {exc}"
            print(f"WARNING: could not load {weights} -> {message}")
            errors.append(message)
    raise RuntimeError("No classification weights could be loaded.\n" + "\n".join(errors))


def train(
    data: Path,
    epochs: int,
    imgsz: int,
    batch: int,
    patience: int,
    seed: int = 42,
    project: Path | None = None,
    name: str | None = None,
) -> tuple[YOLO, Path, str]:
    model, base_weights = load_model()
    started_at = time.time()

    train_args = {
        "data": str(data),
        "epochs": epochs,
        "imgsz": imgsz,
        "batch": batch,
        "patience": patience,
        "seed": seed,
        "deterministic": True,
        "verbose": False,
        # Colour-preserving augmentation settings.
        "hsv_h": 0.0,
        "hsv_s": 0.0,
        "hsv_v": 0.0,
        "erasing": 0.0,
        "auto_augment": None,
        "fliplr": 0.5,
    }
    if project is not None:
        train_args["project"] = str(project)
        if name is not None:
            train_args["name"] = name
            train_args["exist_ok"] = True

    model.train(
        **train_args,
    )
    print(f"\nTraining finished with base weights: {base_weights}")

    if project is not None and name is not None:
        checkpoints = [project / name / "weights" / "best.pt"]
    else:
        # Ultralytics auto-increments the run folder, so identify the
        # checkpoint written by this run via its modification time.
        checkpoints = [
            path
            for path in (ROOT / "runs" / "classify").glob("train*/weights/best.pt")
            if path.stat().st_mtime >= started_at - 10
        ]
    checkpoints = [path for path in checkpoints if path.is_file()]
    if not checkpoints:
        raise FileNotFoundError(
            "No best.pt written during this training run under runs/classify/"
        )
    best_pt = max(checkpoints, key=lambda path: path.stat().st_mtime)
    print(f"Best checkpoint: {best_pt}")

    # Re-load the best weights so validation/export always use the best model.
    return YOLO(str(best_pt)), best_pt, base_weights


def validate(model: YOLO, data: Path, imgsz: int) -> dict:
    metrics = model.val(data=str(data), imgsz=imgsz, verbose=False)
    results_dict = getattr(metrics, "results_dict", {}) or {}

    top1 = getattr(metrics, "top1", None) or results_dict.get("accuracy/top1")
    top5 = getattr(metrics, "top5", None) or results_dict.get("accuracy/top5")
    val_loss = getattr(metrics, "loss", None)
    if val_loss is None:
        val_loss = results_dict.get("val/loss") or results_dict.get("loss")

    summary = {
        "top1": round(float(top1), 6) if top1 is not None else None,
        "top5": round(float(top5), 6) if top5 is not None else None,
        "val_loss": round(float(val_loss), 6) if val_loss is not None else None,
    }
    print("\n=== Validation metrics ===")
    print(f"  Top-1 accuracy: {summary['top1']}")
    print(f"  Top-5 accuracy: {summary['top5']}")
    print(f"  Validation loss: {summary['val_loss']}")
    return summary


def compute_val_loss(
    checkpoint: Path, data: Path, imgsz: int = 224, batch: int = 64
) -> float:
    """Cross-entropy loss on the validation split.

    Ultralytics' classifier validator reports top-1/top-5 accuracy but does
    not expose a validation loss, so it is computed explicitly here.
    """
    model = YOLO(str(checkpoint)).model
    device = "cuda" if torch.cuda.is_available() else "cpu"
    model = model.to(device).eval()

    # Use Ultralytics' exact inference preprocessing (no ImageNet normalization
    # in this release) so the computed loss matches the trained model.
    preprocess = classify_transforms(size=imgsz)
    name_to_index = {name: int(index) for index, name in model.names.items()}

    samples = []
    val_dir = data / "val"
    for class_dir in sorted(p for p in val_dir.iterdir() if p.is_dir()):
        label = name_to_index[class_dir.name]
        for image_path in sorted(class_dir.glob("*.jpg")):
            samples.append((image_path, label))

    criterion = nn.CrossEntropyLoss(reduction="sum")
    total_loss = 0.0
    with torch.no_grad():
        for start in range(0, len(samples), batch):
            chunk = samples[start : start + batch]
            images = torch.stack(
                [preprocess(Image.open(path).convert("RGB")) for path, _ in chunk]
            ).to(device)
            labels = torch.tensor([label for _, label in chunk], dtype=torch.long).to(device)
            outputs = model(images)
            if isinstance(outputs, (tuple, list)):
                outputs = outputs[1]  # (probabilities, logits)
            total_loss += float(criterion(outputs, labels))

    return total_loss / len(samples)


def export_onnx(model: YOLO, imgsz: int, destination: Path) -> Path:
    print(f"\nExporting best.pt to ONNX (imgsz={imgsz}) ...")
    exported = model.export(format="onnx", imgsz=imgsz)
    exported_path = Path(exported).resolve()
    print(f"  Ultralytics export: {exported_path}")

    destination.parent.mkdir(parents=True, exist_ok=True)
    if exported_path != destination.resolve():
        shutil.copy2(exported_path, destination)
    print(f"  Game-engine copy:   {destination.resolve()}")
    return destination.resolve()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, default=DEFAULT_DATA)
    parser.add_argument("--epochs", type=int, default=40)
    parser.add_argument("--imgsz", type=int, default=224)
    parser.add_argument("--batch", type=int, default=64)
    parser.add_argument("--patience", type=int, default=10)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--export", type=Path, default=DEFAULT_EXPORT)
    args = parser.parse_args()

    if not (args.data / "train").is_dir():
        print(f"ERROR: no train folder in {args.data}. Run prepare_yolo_data.py first.")
        return 1

    try:
        model, best_pt, base_weights = train(
            args.data,
            args.epochs,
            args.imgsz,
            args.batch,
            args.patience,
            seed=args.seed,
        )
        metrics = validate(model, args.data, args.imgsz)
        if metrics["val_loss"] is None:
            metrics["val_loss"] = round(
                compute_val_loss(best_pt, args.data, args.imgsz, args.batch), 6
            )
            print(f"  Validation loss (computed): {metrics['val_loss']}")
        onnx_path = export_onnx(model, args.imgsz, args.export)
    except Exception as exc:
        print(f"ERROR: {exc}")
        return 1

    summary = {
        **metrics,
        "onnx_path": str(onnx_path),
        "checkpoint": str(best_pt.resolve()),
        "base_weights": base_weights,
        "imgsz": args.imgsz,
        "epochs": args.epochs,
        "batch": args.batch,
        "patience": args.patience,
        "seed": args.seed,
    }
    SUMMARY_PATH.write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"\nSummary written to {SUMMARY_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
