#!/usr/bin/env python3
"""Download and pre-label a landscape image dataset for Photalchemy cards.

Images are streamed from ``huggan/LHQ`` (never fully downloaded), with a
documented public LHQ mirror fallback because that Hub repo is unavailable,
then resized to 512x512, stored under ``dataset/images/`` and described in
``dataset/metadata.csv``.

The colour rules mirror the deterministic, non-ML photo-to-card approach used
by the Flutter app (``ColorFeatureExtractor`` / ``CardGenerator``): this script
only produces labels and statistics, it does not train a model.

Usage:
    python fetch_dataset.py                          # 5000 images into ./dataset
    python fetch_dataset.py --append 500000          # add 500k images, resume-safe
    python fetch_dataset.py --count 100              # quick smoke test

``--append N`` adds N images after the rows already present in metadata.csv,
skipping the corresponding stream records so no photo is duplicated. The
metadata file is checkpointed every N images, so an interrupted run can simply
be started again with the same command.
"""

from __future__ import annotations

import argparse
import io
import sys
from pathlib import Path

import cv2
import numpy as np
import pandas as pd
from datasets import load_dataset
from PIL import Image, ImageOps
from tqdm import tqdm

# ``huggan/LHQ`` was requested but is not published under that ID on the Hub
# (the API returns 401). The first public LHQ mirror below is used as a
# fallback so the pipeline still produces real LHQ landscape photographs.
DATASET_CANDIDATES: tuple[str, ...] = (
    "huggan/LHQ",
    "larrygzlb1994/lhq_256",  # LHQ images, 256x256 source
)
SPLIT = "train"
IMAGE_SIZE = 512
TARGET_COUNT = 5000

# OpenCV's HSV hue channel is 0..179 (360 degrees compressed by 2).
HUE_BANDS: tuple[tuple[int, int, str], ...] = (
    (0, 12, "Ates_Volkanik"),       # red
    (12, 25, "Ates_Volkanik"),      # orange
    (25, 38, "Toprak_Gunbatimi"),   # yellow
    (38, 50, "Doga_Orman"),         # yellow-green
    (50, 85, "Doga_Orman"),         # green
    (85, 100, "Su_Okyanus"),        # cyan
    (100, 130, "Su_Okyanus"),       # blue
    (130, 150, "Mistik_Sihir"),     # violet
    (150, 165, "Mistik_Sihir"),     # magenta
    (165, 180, "Golge_Kozmik"),     # pink / crimson
)

RARITY_ORDER = ("Common", "Rare", "Epic", "Legendary")

# Safety valve so a broken stream cannot spin forever.
MAX_SCAN_MULTIPLIER = 25
MAX_CONSECUTIVE_ERRORS = 200
EXPECTED_COLUMNS = (
    "id",
    "filename",
    "source_dataset",
    "width",
    "height",
    "colorfulness",
    "mean_saturation",
    "mean_brightness",
    "dominant_hue",
    "card_type",
    "rarity",
)


def coerce_image(value: object) -> Image.Image:
    """Accept the image representations produced by ``datasets`` (PIL, bytes, path)."""
    if isinstance(value, Image.Image):
        return value
    if isinstance(value, dict):
        if value.get("bytes"):
            return Image.open(io.BytesIO(value["bytes"]))
        if value.get("path"):
            return Image.open(value["path"])
    if isinstance(value, (bytes, bytearray)):
        return Image.open(io.BytesIO(value))
    if isinstance(value, str):
        return Image.open(value)
    raise TypeError(f"Unsupported image value type: {type(value)!r}")


def find_image(row: dict) -> object:
    """Locate the image field regardless of the exact LHQ column layout."""
    for key in ("image", "img", "photo", "picture", "url"):
        if key in row and row[key] is not None:
            return row[key]
    for value in row.values():
        if isinstance(value, (Image.Image, dict, bytes, bytearray)):
            return value
    raise KeyError("No image-like column found in dataset row")


def to_square(image: Image.Image, size: int = IMAGE_SIZE) -> np.ndarray:
    """Center-crop to a square and resize; returns an RGB uint8 NumPy array."""
    image = image.convert("RGB")
    cropped = ImageOps.fit(image, (size, size), method=Image.Resampling.LANCZOS)
    cropped.load()  # force decode so truncated files fail here, not later
    return np.asarray(cropped, dtype=np.uint8)


def colorfulness(rgb: np.ndarray) -> float:
    """Hasler & Süsstrunk (2003) colourfulness score."""
    r = rgb[..., 0].astype(np.float32)
    g = rgb[..., 1].astype(np.float32)
    b = rgb[..., 2].astype(np.float32)
    rg = r - g
    yb = 0.5 * (r + g) - b
    sigma_rg, sigma_yb = rg.std(), yb.std()
    mean_rg, mean_yb = rg.mean(), yb.mean()
    return float(
        np.sqrt(sigma_rg * sigma_rg + sigma_yb * sigma_yb)
        + 0.3 * np.sqrt(mean_rg * mean_rg + mean_yb * mean_yb)
    )


def hsv_features(rgb: np.ndarray) -> tuple[float, float, int]:
    """Mean saturation, mean brightness and the dominant hue (0..179)."""
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV)
    hue = hsv[..., 0].astype(np.int32)
    saturation = hsv[..., 1].astype(np.float32) / 255.0
    brightness = hsv[..., 2].astype(np.float32) / 255.0

    # Saturation-and-value weighting keeps grey/black pixels from dominating
    # the hue vote, which is important for dark landscape photos.
    weights = (saturation * brightness).ravel()
    hue_flat = hue.ravel()
    histogram = np.bincount(hue_flat, weights=weights, minlength=180)
    if not np.isfinite(histogram.sum()) or histogram.sum() <= 0:
        histogram = np.bincount(hue_flat, minlength=180)
    dominant_hue = int(np.argmax(histogram))

    return float(saturation.mean()), float(brightness.mean()), dominant_hue


def card_type(hue: int, brightness: float, saturation: float) -> str:
    """Map the dominant hue to one of the six Photalchemy card families."""
    # Hue is meaningless for near-achromatic frames (fog, snow, monochrome)
    # and very dark frames read as cosmic/shadow regardless of their hue vote.
    if brightness < 0.12 or saturation < 0.08:
        return "Golge_Kozmik"
    for low, high, name in HUE_BANDS:
        if low <= hue < high:
            return name
    return "Golge_Kozmik"


def assign_rarity(values: np.ndarray) -> np.ndarray:
    """Percentile slicing of colorfulness: 50/30/15/5 Common..Legendary."""
    count = len(values)
    if count == 0:
        return np.array([], dtype=object)
    ranks = np.empty(count, dtype=np.int64)
    ranks[np.argsort(values, kind="mergesort")] = np.arange(count)
    percentile = ranks / (count - 1) * 100.0 if count > 1 else np.zeros(count)
    return np.where(
        percentile >= 95.0,
        "Legendary",
        np.where(
            percentile >= 80.0,
            "Epic",
            np.where(percentile >= 50.0, "Rare", "Common"),
        ),
    )


def open_stream(candidates: tuple[str, ...]) -> tuple[object, str]:
    """Open the first reachable dataset stream, logging any fallback."""
    errors = []
    for name in candidates:
        try:
            stream = load_dataset(name, split=SPLIT, streaming=True)
            print(f"  Using dataset: {name} (streaming=True)")
            return stream, name
        except Exception as exc:
            errors.append(f"{name}: {type(exc).__name__}: {exc}")
            print(f"  WARNING: cannot open {name}: {type(exc).__name__}: {exc}")
    raise RuntimeError(
        "None of the candidate datasets could be opened.\n  " + "\n  ".join(errors)
    )


def load_existing(output_dir: Path) -> pd.DataFrame:
    """Load previously saved metadata, or return an empty correctly-typed frame."""
    path = output_dir / "metadata.csv"
    if not path.is_file():
        return pd.DataFrame(columns=EXPECTED_COLUMNS)
    frame = pd.read_csv(path)
    missing = set(EXPECTED_COLUMNS).difference(frame.columns)
    if missing:
        raise ValueError(f"Existing metadata.csv is missing columns: {sorted(missing)}")
    return frame[list(EXPECTED_COLUMNS)]


def write_metadata(frame: pd.DataFrame, path: Path) -> None:
    """Atomically write metadata so a crash never leaves a half-written CSV."""
    temporary = path.with_name(path.name + ".tmp")
    frame.to_csv(temporary, index=False, encoding="utf-8")
    temporary.replace(path)


def combined_frame(existing: pd.DataFrame, records: list[dict]) -> pd.DataFrame:
    """Merge saved rows with new ones and recompute rarity over the whole set."""
    frame = pd.concat(
        [existing, pd.DataFrame(records, columns=EXPECTED_COLUMNS)],
        ignore_index=True,
    )
    frame["rarity"] = assign_rarity(frame["colorfulness"].to_numpy(dtype=np.float64))
    return frame[list(EXPECTED_COLUMNS)]


def fetch(
    target_total: int,
    output_dir: Path,
    candidates: tuple[str, ...],
    checkpoint_every: int,
) -> pd.DataFrame:
    images_dir = output_dir / "images"
    images_dir.mkdir(parents=True, exist_ok=True)
    metadata_path = output_dir / "metadata.csv"

    existing = load_existing(output_dir)
    start_index = len(existing)
    if start_index >= target_total:
        print(f"Already have {start_index} images; target is {target_total}. Nothing to do.")
        return existing

    print("[1/3] Opening a Hugging Face landscape stream ...")
    dataset, source_dataset = open_stream(candidates)
    if start_index:
        print(f"  Resuming: skipping first {start_index} stream records ...")
        dataset = dataset.skip(start_index)

    records: list[dict] = []
    skipped = 0
    scanned = 0
    consecutive_errors = 0
    to_add = target_total - start_index
    max_scan = max(to_add, target_total) * MAX_SCAN_MULTIPLIER

    print(f"[2/3] Fetching and labelling {to_add} images into {images_dir} ...")
    iterator = iter(dataset)
    with tqdm(total=to_add, desc="landscape cards", unit="img") as progress:
        while len(records) < to_add and scanned < max_scan:
            try:
                row = next(iterator)
            except StopIteration:
                print("  Stream exhausted before the target count was reached.")
                break
            except Exception as exc:  # network hiccup / malformed stream record
                skipped += 1
                consecutive_errors += 1
                if consecutive_errors >= MAX_CONSECUTIVE_ERRORS:
                    print(f"  Too many consecutive stream errors ({exc}); stopping.")
                    break
                continue

            scanned += 1
            consecutive_errors = 0
            index = start_index + len(records)
            filename = f"landscape_{index:05d}.jpg"
            destination = images_dir / filename

            try:
                rgb = to_square(coerce_image(find_image(row)))
                with Image.fromarray(rgb) as prepared:
                    prepared.save(destination, format="JPEG", quality=90, optimize=True)

                cf = colorfulness(rgb)
                mean_saturation, mean_brightness, dominant_hue = hsv_features(rgb)
                records.append(
                    {
                        "id": f"landscape_{index:05d}",
                        "filename": filename,
                        "source_dataset": source_dataset,
                        "width": IMAGE_SIZE,
                        "height": IMAGE_SIZE,
                        "colorfulness": round(cf, 4),
                        "mean_saturation": round(mean_saturation, 6),
                        "mean_brightness": round(mean_brightness, 6),
                        "dominant_hue": dominant_hue,
                        "card_type": card_type(
                            dominant_hue, mean_brightness, mean_saturation
                        ),
                    }
                )
                progress.update(1)
                if checkpoint_every and len(records) % checkpoint_every == 0:
                    write_metadata(combined_frame(existing, records), metadata_path)
                    print(f"\n  Checkpoint: {start_index + len(records)} rows saved.")
            except Exception as exc:  # corrupt image, decode error, disk error
                skipped += 1
                destination.unlink(missing_ok=True)
                continue

    if not records:
        raise RuntimeError(
            "No usable images were fetched. Check network access to Hugging Face "
            "and that one of the candidate datasets is reachable."
        )

    frame = combined_frame(existing, records)
    write_metadata(frame, metadata_path)

    print(
        f"\n  Scanned {scanned} records, saved {len(records)} new images, "
        f"skipped {skipped} broken/unreadable records."
    )
    print(f"[3/3] Wrote {metadata_path} ({len(frame)} total rows)")
    return frame


def report(frame: pd.DataFrame) -> None:
    print("\n=== Rarity distribution (colorfulness percentiles) ===")
    rarities = frame["rarity"].value_counts().reindex(RARITY_ORDER, fill_value=0)
    for name, count in rarities.items():
        print(f"  {name:<12} {count:>6}  ({count / len(frame) * 100:5.2f}%)")

    cf = frame["colorfulness"]
    print(
        "  Cutoffs: "
        f"P50={np.percentile(cf, 50):.2f}  "
        f"P80={np.percentile(cf, 80):.2f}  "
        f"P95={np.percentile(cf, 95):.2f}"
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--count", type=int, default=TARGET_COUNT, help="absolute target number of images"
    )
    parser.add_argument(
        "--append",
        type=int,
        default=None,
        help="add this many images after the rows already in metadata.csv",
    )
    parser.add_argument(
        "--checkpoint-every",
        type=int,
        default=5000,
        help="write metadata.csv every N new images (0 disables checkpoints)",
    )
    parser.add_argument(
        "--dataset",
        default=None,
        help="force one dataset repo id instead of the candidate fallback list",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=Path(__file__).resolve().parent / "dataset",
        help="dataset output directory (default: ./dataset next to this script)",
    )
    args = parser.parse_args()
    if args.count < 1:
        parser.error("--count must be at least 1")
    if args.append is not None and args.append < 1:
        parser.error("--append must be at least 1")
    if args.checkpoint_every < 0:
        parser.error("--checkpoint-every cannot be negative")

    existing_count = len(load_existing(args.output_dir))
    target_total = existing_count + args.append if args.append is not None else args.count
    print(
        f"Existing rows: {existing_count} | target total: {target_total} | "
        f"to add: {max(0, target_total - existing_count)}"
    )

    candidates = (args.dataset,) if args.dataset else DATASET_CANDIDATES
    try:
        frame = fetch(target_total, args.output_dir, candidates, args.checkpoint_every)
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    report(frame)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
