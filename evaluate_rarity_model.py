#!/usr/bin/env python3
"""Run grouped 5-fold, 5-seed evaluation for the on-device YOLO rarity model."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import random
from datetime import datetime
from pathlib import Path

import numpy as np
import pandas as pd
import torch
from PIL import Image
from sklearn.metrics import confusion_matrix
from sklearn.model_selection import StratifiedGroupKFold
from torch.utils.data import DataLoader, Dataset
from ultralytics.data.augment import classify_transforms
from ultralytics import YOLO

from train_rarity_model import train as train_model

ROOT = Path(__file__).resolve().parent
CLASSES = ("Common", "Rare", "Epic", "Legendary")
DEFAULT_METADATA = ROOT / "dataset" / "metadata.csv"
DEFAULT_IMAGES = ROOT / "dataset" / "images"
DEFAULT_WORK_ROOT = ROOT / "runs" / "rarity-crossvalidation"
DEFAULT_RESULTS_ROOT = ROOT / "ml" / "rarity-evaluation"
DEFAULT_SEEDS = (17, 29, 41, 53, 67)
BOOTSTRAP_SEED = 1337


class ImageRows(Dataset):
    def __init__(self, rows: pd.DataFrame, class_to_index: dict[str, int], size: int):
        self.rows = rows.reset_index(drop=True)
        self.class_to_index = class_to_index
        self.transform = classify_transforms(size=size)

    def __len__(self) -> int:
        return len(self.rows)

    def __getitem__(self, index: int):
        row = self.rows.iloc[index]
        with Image.open(row["image_path"]) as image:
            tensor = self.transform(image.convert("RGB"))
        return tensor, self.class_to_index[row["rarity"]], index


def _sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def fingerprint_groups(
    metadata: pd.DataFrame, images: Path, cache_path: Path
) -> tuple[pd.DataFrame, int]:
    """Group byte-identical images; unmatched images form singleton groups."""
    cache_path.parent.mkdir(parents=True, exist_ok=True)
    image_paths = {path.name: path for path in images.glob("*.jpg")}
    missing = sorted(set(metadata["filename"]) - set(image_paths))
    if missing:
        raise FileNotFoundError(f"{len(missing)} metadata images are missing")

    cached = None
    if cache_path.is_file():
        candidate = pd.read_csv(cache_path)
        current = metadata[["filename"]].copy()
        current["size"] = current["filename"].map(
            lambda name: image_paths[name].stat().st_size
        )
        current["mtime_ns"] = current["filename"].map(
            lambda name: image_paths[name].stat().st_mtime_ns
        )
        if (
            list(candidate["filename"]) == list(current["filename"])
            and np.array_equal(candidate["size"].to_numpy(), current["size"].to_numpy())
            and np.array_equal(
                candidate["mtime_ns"].to_numpy(), current["mtime_ns"].to_numpy()
            )
        ):
            cached = candidate

    if cached is None:
        rows = []
        for index, name in enumerate(metadata["filename"], start=1):
            path = image_paths[name]
            rows.append(
                {
                    "filename": name,
                    "size": path.stat().st_size,
                    "mtime_ns": path.stat().st_mtime_ns,
                    "sha256": _sha256(path),
                }
            )
            if index % 10000 == 0:
                print(f"Hashed {index}/{len(metadata)} images")
        cached = pd.DataFrame(rows)
        cached.to_csv(cache_path, index=False)

    fingerprint_by_name = dict(zip(cached["filename"], cached["sha256"]))
    grouped = metadata.copy()
    grouped["group_id"] = grouped["filename"].map(fingerprint_by_name)
    return grouped, grouped["group_id"].nunique()


def colorfulness_baseline(
    train_values: np.ndarray, test_values: np.ndarray
) -> np.ndarray:
    """Reproduce the percentile rarity rule using training-fold cutoffs only."""
    thresholds = np.quantile(train_values, [0.50, 0.80, 0.95])
    return np.asarray(CLASSES)[np.digitize(test_values, thresholds)]


def select_training_subset(
    metadata: pd.DataFrame,
    indices: np.ndarray,
    fraction: float,
    seed: int,
) -> np.ndarray:
    if fraction == 1:
        return indices
    split_count = round(1 / fraction)
    if split_count < 2 or not np.isclose(1 / split_count, fraction):
        raise ValueError("Training fraction must be 1 or the reciprocal of an integer")
    subset_splitter = StratifiedGroupKFold(
        n_splits=split_count,
        shuffle=True,
        random_state=seed,
    )
    _, selected = next(
        subset_splitter.split(
            np.zeros(len(indices)),
            metadata.iloc[indices]["rarity"].to_numpy(),
            metadata.iloc[indices]["group_id"].to_numpy(),
        )
    )
    return indices[selected]


def _metrics_from_confusion(confusion: np.ndarray) -> dict[str, float]:
    class_totals = confusion.sum(axis=1)
    recalls = np.divide(
        confusion.diagonal(),
        class_totals,
        out=np.zeros(len(CLASSES), dtype=np.float64),
        where=class_totals != 0,
    )
    predicted_totals = confusion.sum(axis=0)
    precisions = np.divide(
        confusion.diagonal(),
        predicted_totals,
        out=np.zeros(len(CLASSES), dtype=np.float64),
        where=predicted_totals != 0,
    )
    f1 = np.divide(
        2 * precisions * recalls,
        precisions + recalls,
        out=np.zeros(len(CLASSES), dtype=np.float64),
        where=(precisions + recalls) != 0,
    )
    return {
        "accuracy": float(confusion.trace() / confusion.sum()),
        "macro_f1": float(f1.mean()),
        "balanced_accuracy": float(recalls.mean()),
    }


def _metric_values(y_true: np.ndarray, y_pred: np.ndarray) -> dict[str, float]:
    confusion = confusion_matrix(y_true, y_pred, labels=CLASSES)
    return _metrics_from_confusion(confusion)


def _predict(model: YOLO, rows: pd.DataFrame, imgsz: int, batch: int):
    network = model.model
    device = "cuda" if torch.cuda.is_available() else "cpu"
    network.to(device).eval()
    index_to_class = {int(index): name for index, name in model.names.items()}
    class_to_index = {name: index for index, name in index_to_class.items()}
    loader = DataLoader(
        ImageRows(rows, class_to_index, imgsz),
        batch_size=batch,
        shuffle=False,
        num_workers=min(4, os.cpu_count() or 1),
        pin_memory=device == "cuda",
    )

    predictions: list[str | None] = [None] * len(rows)
    with torch.inference_mode():
        for images, _, indices in loader:
            output = network(images.to(device, non_blocking=True))
            logits = output[1] if isinstance(output, (tuple, list)) else output
            labels = logits.argmax(dim=1).cpu().tolist()
            for index, label in zip(indices.tolist(), labels):
                predictions[index] = index_to_class[label]

    if any(label is None for label in predictions):
        raise RuntimeError("Inference did not return a prediction for every image")
    return np.asarray(predictions, dtype=object)


def _aggregate_metrics(values: list[dict[str, float]]) -> dict[str, float]:
    return {
        metric: float(np.mean([row[metric] for row in values]))
        for metric in ("accuracy", "macro_f1", "balanced_accuracy")
    }


def grouped_bootstrap(
    predictions_by_fold: dict,
    bootstrap_samples: int,
    seed: int,
) -> dict[str, dict[str, dict[str, float]]]:
    """Bootstrap test groups within folds, pairing model seeds and baselines."""
    rng = np.random.default_rng(seed)
    methods = ("yolo", "majority", "colorfulness")
    metric_names = ("accuracy", "macro_f1", "balanced_accuracy")
    samples = {
        method: {metric: [] for metric in metric_names} for method in methods
    }

    prepared_folds = {}
    class_to_index = {name: index for index, name in enumerate(CLASSES)}
    for fold_number, fold_data in predictions_by_fold.items():
        _, group_codes = np.unique(fold_data["groups"], return_inverse=True)
        group_count = int(group_codes.max()) + 1
        truth_indices = np.fromiter(
            (class_to_index[label] for label in fold_data["truth"]),
            dtype=np.int8,
            count=len(group_codes),
        )
        group_confusions = {"yolo": {}}
        for seed, predictions in fold_data["yolo"].items():
            predicted_indices = np.fromiter(
                (class_to_index[label] for label in predictions),
                dtype=np.int8,
                count=len(group_codes),
            )
            confusion_by_group = np.zeros(
                (group_count, len(CLASSES), len(CLASSES)),
                dtype=np.int32,
            )
            np.add.at(
                confusion_by_group,
                (group_codes, truth_indices, predicted_indices),
                1,
            )
            group_confusions["yolo"][seed] = confusion_by_group

        for method in ("majority", "colorfulness"):
            predicted_indices = np.fromiter(
                (class_to_index[label] for label in fold_data[method]),
                dtype=np.int8,
                count=len(group_codes),
            )
            confusion_by_group = np.zeros(
                (group_count, len(CLASSES), len(CLASSES)),
                dtype=np.int32,
            )
            np.add.at(
                confusion_by_group,
                (group_codes, truth_indices, predicted_indices),
                1,
            )
            group_confusions[method] = confusion_by_group
        prepared_folds[fold_number] = (group_count, group_confusions)

    for _ in range(bootstrap_samples):
        per_method = {method: [] for method in methods}
        for group_count, group_confusions in prepared_folds.values():
            selected = rng.integers(0, group_count, size=group_count)
            sample_counts = np.bincount(selected, minlength=group_count)
            yolo_seed_scores = [
                _metrics_from_confusion(
                    np.tensordot(sample_counts, confusion_by_group, axes=(0, 0))
                )
                for confusion_by_group in group_confusions["yolo"].values()
            ]
            per_method["yolo"].append(_aggregate_metrics(yolo_seed_scores))
            for method in ("majority", "colorfulness"):
                confusion = np.tensordot(
                    sample_counts,
                    group_confusions[method],
                    axes=(0, 0),
                )
                per_method[method].append(_metrics_from_confusion(confusion))

        for method in methods:
            averaged = _aggregate_metrics(per_method[method])
            for metric in metric_names:
                samples[method][metric].append(averaged[metric])

    return {
        method: {
            metric: {
                "low": float(np.percentile(values, 2.5)),
                "high": float(np.percentile(values, 97.5)),
            }
            for metric, values in metric_values.items()
        }
        for method, metric_values in samples.items()
    }


def _link_image(source: Path, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    try:
        os.link(source, destination)
    except OSError:
        print("Hard links unavailable; copying evaluation images instead.")
        import shutil

        shutil.copy2(source, destination)


def _materialize_split(
    metadata: pd.DataFrame, indices: np.ndarray, root: Path, split_name: str
) -> None:
    for index in indices:
        row = metadata.iloc[int(index)]
        _link_image(
            Path(row["image_path"]),
            root / split_name / row["rarity"] / row["filename"],
        )


def _build_fold_data(
    metadata: pd.DataFrame,
    train_indices: np.ndarray,
    val_indices: np.ndarray,
    root: Path,
) -> None:
    _materialize_split(metadata, train_indices, root, "train")
    _materialize_split(metadata, val_indices, root, "val")


def run(args: argparse.Namespace) -> Path:
    random.seed(BOOTSTRAP_SEED)
    np.random.seed(BOOTSTRAP_SEED)
    torch.manual_seed(BOOTSTRAP_SEED)

    metadata = pd.read_csv(args.metadata)
    required = {"filename", "rarity", "colorfulness"}
    missing = required.difference(metadata.columns)
    if missing:
        raise ValueError(f"Metadata is missing columns: {sorted(missing)}")
    unknown = set(metadata["rarity"]) - set(CLASSES)
    if unknown:
        raise ValueError(f"Unexpected rarity labels: {sorted(unknown)}")
    metadata["image_path"] = metadata["filename"].map(
        lambda name: str(args.images / name)
    )

    run_id = args.resume_run_id or datetime.now().strftime("%Y%m%d-%H%M%S")
    work_dir = args.work_root / run_id
    result_dir = args.results_root / run_id
    if args.resume_run_id:
        if not work_dir.is_dir() or not result_dir.is_dir():
            raise FileNotFoundError(f"Evaluation run {run_id} does not exist")
        if (result_dir / "summary.json").exists():
            raise FileExistsError(f"Evaluation run {run_id} already has a summary")
    else:
        work_dir.mkdir(parents=True, exist_ok=False)
        result_dir.mkdir(parents=True, exist_ok=False)

    training_metadata_path = work_dir / "training_metadata.json"
    if training_metadata_path.is_file():
        training_metadata = json.loads(
            training_metadata_path.read_text(encoding="utf-8")
        )
        base_weights_by_fit = training_metadata.get("base_weights_by_fit", {})
    else:
        base_weights_by_fit = {}

    metadata, group_count = fingerprint_groups(
        metadata, args.images, args.work_root / "image_groups.csv"
    )
    labels = metadata["rarity"].to_numpy()
    groups = metadata["group_id"].to_numpy()
    values = metadata["colorfulness"].to_numpy(dtype=np.float64)
    splitter = StratifiedGroupKFold(
        n_splits=args.folds, shuffle=True, random_state=args.split_seed
    )
    splits = list(splitter.split(np.zeros(len(metadata)), labels, groups))
    if len(splits) != args.folds:
        raise RuntimeError("Grouped split did not produce the requested fold count")

    fold_predictions = {}
    metric_rows = []
    fold_assignment = np.full(len(metadata), -1, dtype=np.int16)
    training_sizes = {}
    seeds = tuple(args.seeds)

    for fold_number, (outer_train, outer_test) in enumerate(splits, start=1):
        fold_assignment[outer_test] = fold_number
        fold_root = work_dir / f"fold-{fold_number:02d}"
        inner_splitter = StratifiedGroupKFold(
            n_splits=10,
            shuffle=True,
            random_state=args.split_seed + fold_number,
        )
        inner_train_rel, inner_val_rel = next(
            inner_splitter.split(
                np.zeros(len(outer_train)),
                labels[outer_train],
                groups[outer_train],
            )
        )
        fit_pool = outer_train[inner_train_rel]
        val_indices = outer_train[inner_val_rel]
        train_indices = select_training_subset(
            metadata,
            fit_pool,
            args.train_fraction,
            seed=args.split_seed + fold_number,
        )
        training_sizes[str(fold_number)] = {
            "fit_pool": int(len(fit_pool)),
            "train": int(len(train_indices)),
            "fraction_of_fit_pool": float(len(train_indices) / len(fit_pool)),
        }
        if set(groups[train_indices]) & set(groups[val_indices]):
            raise RuntimeError("Image group leaked between train and validation")
        if set(groups[outer_train]) & set(groups[outer_test]):
            raise RuntimeError("Image group leaked between train and test")

        if not args.resume_run_id:
            _build_fold_data(metadata, train_indices, val_indices, fold_root)
        test = metadata.iloc[outer_test].reset_index(drop=True)
        truth = test["rarity"].to_numpy()
        majority_label = metadata.iloc[train_indices]["rarity"].value_counts().idxmax()
        majority = np.full(len(test), majority_label, dtype=object)
        color_rule = colorfulness_baseline(
            values[train_indices],
            test["colorfulness"].to_numpy(dtype=np.float64),
        )
        fold_data = {
            "groups": test["group_id"].to_numpy(),
            "truth": truth,
            "majority": majority,
            "colorfulness": color_rule,
            "yolo": {},
        }
        metric_rows.extend(
            [
                {
                    "fold": fold_number,
                    "seed": "baseline",
                    "method": "majority",
                    **_metric_values(truth, majority),
                },
                {
                    "fold": fold_number,
                    "seed": "baseline",
                    "method": "colorfulness",
                    **_metric_values(truth, color_rule),
                },
            ]
        )

        for seed in seeds:
            run_name = f"fold-{fold_number:02d}-seed-{seed}"
            if args.resume_run_id:
                checkpoint = (
                    work_dir
                    / "ultralytics"
                    / run_name
                    / "weights"
                    / "best.pt"
                )
                if not checkpoint.is_file():
                    raise FileNotFoundError(f"Missing checkpoint: {checkpoint}")
                model = YOLO(str(checkpoint))
                base_weights = base_weights_by_fit.get(run_name)
                if base_weights is None:
                    raise ValueError(
                        f"Cannot resume {run_name}: actual base weights are missing "
                        f"from {training_metadata_path}"
                    )
            else:
                model, checkpoint, base_weights = train_model(
                    fold_root,
                    epochs=args.epochs,
                    imgsz=args.imgsz,
                    batch=args.batch,
                    patience=args.patience,
                    seed=seed,
                    project=work_dir / "ultralytics",
                    name=run_name,
                )
                base_weights_by_fit[run_name] = base_weights
                training_metadata_path.write_text(
                    json.dumps(
                        {"base_weights_by_fit": base_weights_by_fit},
                        indent=2,
                    ),
                    encoding="utf-8",
                )
            predicted = _predict(model, test, args.imgsz, args.batch)
            fold_data["yolo"][seed] = predicted
            metric_rows.append(
                {
                    "fold": fold_number,
                    "seed": seed,
                    "method": "yolo",
                    **_metric_values(truth, predicted),
                    "checkpoint": checkpoint.resolve()
                    .relative_to(work_dir.resolve())
                    .as_posix(),
                }
            )
            del model
            if torch.cuda.is_available():
                torch.cuda.empty_cache()

            pd.DataFrame(metric_rows).to_csv(
                result_dir / "run_metrics.csv", index=False
            )
            print(f"Completed fold {fold_number}/{args.folds}, seed {seed}")

        fold_predictions[fold_number] = fold_data

    if (fold_assignment < 0).any():
        raise RuntimeError("Some images were not assigned to a test fold")

    bootstrap = grouped_bootstrap(
        fold_predictions,
        bootstrap_samples=args.bootstrap_samples,
        seed=BOOTSTRAP_SEED,
    )
    metrics_frame = pd.DataFrame(metric_rows)
    point_estimates = {
        method: {
            metric: float(
                metrics_frame.loc[metrics_frame["method"] == method, metric].mean()
            )
            for metric in ("accuracy", "macro_f1", "balanced_accuracy")
        }
        for method in ("yolo", "majority", "colorfulness")
    }
    summary = {
        "run_id": run_id,
        "task": "four-class image rarity classification",
        "data": {
            "metadata": args.metadata.name,
            "metadata_sha256": _sha256(args.metadata),
            "images": len(metadata),
            "source_dataset": metadata["source_dataset"].value_counts().to_dict()
            if "source_dataset" in metadata
            else None,
            "class_counts": metadata["rarity"].value_counts().to_dict(),
            "grouping": "Exact SHA-256 duplicates share a group; otherwise singleton.",
            "groups": int(group_count),
        },
        "validation": {
            "outer_folds": args.folds,
            "inner_validation": "10% grouped split of each outer training fold",
            "training_fraction_of_inner_train": args.train_fraction,
            "training_sizes_by_fold": training_sizes,
            "split_seed": args.split_seed,
            "training_seeds": list(seeds),
            "bootstrap_samples": args.bootstrap_samples,
            "bootstrap_seed": BOOTSTRAP_SEED,
            "ci": "2.5th and 97.5th percentiles from paired group bootstrap within folds",
        },
        "training": {
            "base_weights": sorted(set(base_weights_by_fit.values())),
            "base_weights_by_fit": base_weights_by_fit,
            "epochs": args.epochs,
            "patience": args.patience,
            "batch": args.batch,
            "image_size": args.imgsz,
            "device": torch.cuda.get_device_name(0)
            if torch.cuda.is_available()
            else "CPU",
            "torch": torch.__version__,
            "ultralytics": __import__("ultralytics").__version__,
            "scikit_learn": __import__("sklearn").__version__,
        },
        "metrics_mean": point_estimates,
        "group_bootstrap_95_ci": bootstrap,
        "label_note": (
            "Labels are pseudo-labels assigned by global colorfulness percentiles; "
            "the task measures agreement with that labeling rule."
        ),
    }
    (result_dir / "summary.json").write_text(
        json.dumps(summary, indent=2), encoding="utf-8"
    )
    metrics_frame.to_csv(result_dir / "run_metrics.csv", index=False)
    print(f"\nEvaluation report: {result_dir}")
    return result_dir


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--metadata", type=Path, default=DEFAULT_METADATA)
    parser.add_argument("--images", type=Path, default=DEFAULT_IMAGES)
    parser.add_argument("--work-root", type=Path, default=DEFAULT_WORK_ROOT)
    parser.add_argument("--results-root", type=Path, default=DEFAULT_RESULTS_ROOT)
    parser.add_argument("--folds", type=int, default=5)
    parser.add_argument("--seeds", type=int, nargs="+", default=DEFAULT_SEEDS)
    parser.add_argument("--split-seed", type=int, default=2026)
    parser.add_argument("--epochs", type=int, default=40)
    parser.add_argument("--patience", type=int, default=10)
    parser.add_argument("--train-fraction", type=float, default=0.1)
    parser.add_argument("--resume-run-id", type=str)
    parser.add_argument("--imgsz", type=int, default=224)
    parser.add_argument("--batch", type=int, default=64)
    parser.add_argument("--bootstrap-samples", type=int, default=1000)
    args = parser.parse_args()
    if args.folds != 5:
        parser.error("--folds must be 5 to match the evaluation protocol")
    if len(args.seeds) < 5 or len(set(args.seeds)) != len(args.seeds):
        parser.error("Provide at least five distinct random seeds")
    if args.bootstrap_samples < 1000:
        parser.error("Use at least 1000 bootstrap samples")
    if not 0 < args.train_fraction <= 1:
        parser.error("--train-fraction must be greater than 0 and at most 1")
    split_count = round(1 / args.train_fraction)
    if args.train_fraction != 1 and (
        split_count < 2 or not np.isclose(1 / split_count, args.train_fraction)
    ):
        parser.error("--train-fraction must be 1 or the reciprocal of an integer")
    if not args.metadata.is_file() or not args.images.is_dir():
        parser.error("Dataset metadata or image directory is missing")

    try:
        run(args)
    except Exception as exc:
        print(f"ERROR: {type(exc).__name__}: {exc}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
