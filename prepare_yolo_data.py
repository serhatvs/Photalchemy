#!/usr/bin/env python3
"""Convert the Photalchemy image dataset into Ultralytics classification layout.

Reads ``dataset/metadata.csv``, makes a stratified 80/20 train/val split on the
``rarity`` column (random_state=42) and copies the JPEGs into::

    yolo_dataset/train/<Rarity>/*.jpg
    yolo_dataset/val/<Rarity>/*.jpg

Ultralytics' classification trainer derives class names from the folder names,
so no data.yaml is required.
"""

from __future__ import annotations

import argparse
import shutil
from pathlib import Path

import pandas as pd
from sklearn.model_selection import train_test_split

CLASSES = ("Common", "Rare", "Epic", "Legendary")
ROOT = Path(__file__).resolve().parent
DEFAULT_METADATA = ROOT / "dataset" / "metadata.csv"
DEFAULT_IMAGES = ROOT / "dataset" / "images"
DEFAULT_OUTPUT = ROOT / "yolo_dataset"


def prepare(metadata: Path, images: Path, output: Path) -> None:
    frame = pd.read_csv(metadata)
    required = {"filename", "rarity"}
    missing_columns = required.difference(frame.columns)
    if missing_columns:
        raise ValueError(f"metadata.csv is missing columns: {sorted(missing_columns)}")

    unknown = sorted(set(frame["rarity"]) - set(CLASSES))
    if unknown:
        raise ValueError(f"Unexpected rarity labels in metadata.csv: {unknown}")

    missing_images = [
        images / filename
        for filename in frame["filename"]
        if not (images / filename).is_file()
    ]
    if missing_images:
        examples = ", ".join(str(path) for path in missing_images[:5])
        raise FileNotFoundError(
            f"{len(missing_images)} required source images are missing; "
            f"examples: {examples}"
        )

    print(f"[1/3] Read {len(frame)} rows from {metadata}")
    train_frame, val_frame = train_test_split(
        frame,
        test_size=0.20,
        random_state=42,
        stratify=frame["rarity"],
    )
    print(
        f"[2/3] Stratified split: train={len(train_frame)}, val={len(val_frame)} "
        "(80/20, random_state=42)"
    )

    # Rebuild the target tree so reruns cannot leave stale images behind.
    for split_name in ("train", "val"):
        split_dir = output / split_name
        if split_dir.exists():
            shutil.rmtree(split_dir)
        for class_name in CLASSES:
            (split_dir / class_name).mkdir(parents=True, exist_ok=True)

    print(f"[3/3] Copying images into {output} ...")
    for split_name, split_frame in (("train", train_frame), ("val", val_frame)):
        for row in split_frame.itertuples(index=False):
            source = images / row.filename
            destination = output / split_name / row.rarity / row.filename
            shutil.copy2(source, destination)

    print("\n=== YOLO-Classify dataset ===")
    for split_name in ("train", "val"):
        counts = {
            class_name: len(list((output / split_name / class_name).glob("*.jpg")))
            for class_name in CLASSES
        }
        total = sum(counts.values())
        print(f"  {split_name}: {total} images")
        for class_name, count in counts.items():
            print(f"    {class_name:<12} {count:>5}")

    print(f"\nReady for training: python train_rarity_model.py --data {output}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--metadata", type=Path, default=DEFAULT_METADATA)
    parser.add_argument("--images", type=Path, default=DEFAULT_IMAGES)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()

    try:
        prepare(args.metadata, args.images, args.output)
    except Exception as exc:
        print(f"ERROR: {exc}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
