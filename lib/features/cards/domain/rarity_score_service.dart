import 'dart:typed_data';
import 'package:photalchemy/features/cards/domain/color_feature_extractor.dart';
import 'package:photalchemy/features/cards/domain/photo_analysis.dart';

/// Continuous 0..100 visual rarity score produced from photo pixels before
/// local location modifiers are applied.
class RarityScoreResult {
  const RarityScoreResult({
    required this.visualScore,
    required this.pCommon,
    required this.pRare,
    required this.pEpic,
    required this.pLegendary,
    required this.modelVersion,
  });

  /// Mathematical visual score in `[0.0, 100.0]`:
  /// `10 * pCommon + 40 * pRare + 75 * pEpic + 100 * pLegendary`.
  final double visualScore;
  final double pCommon;
  final double pRare;
  final double pEpic;
  final double pLegendary;
  final String modelVersion;
}

/// Pure mathematical helpers matching `train_rarity_model.py` and `test_inference.py`.
class RarityScoreMath {
  const RarityScoreMath._();

  static const int modelInputSize = 224;

  /// Computes the continuous 0..100 rarity expectation score defined in `test_inference.py`.
  static double computeWeightedScore({
    required double pCommon,
    required double pRare,
    required double pEpic,
    required double pLegendary,
  }) {
    final score =
        pCommon * 10.0 + pRare * 40.0 + pEpic * 75.0 + pLegendary * 100.0;
    if (!score.isFinite) return 10.0;
    return score.clamp(0.0, 100.0).toDouble();
  }

  /// Maps Ultralytics alphabetical class output (`{0: Common, 1: Epic, 2: Legendary, 3: Rare}`)
  /// into a [RarityScoreResult].
  static RarityScoreResult fromUltralyticsProbs(
    List<double> probs, {
    String modelVersion = 'yolo11n-cls-onnx',
  }) {
    if (probs.length != 4) {
      throw ArgumentError.value(
        probs.length,
        'probs.length',
        'Expected 4 class probabilities from rarity_model.onnx',
      );
    }
    final pCommon = probs[0].clamp(0.0, 1.0).toDouble();
    final pEpic = probs[1].clamp(0.0, 1.0).toDouble();
    final pLegendary = probs[2].clamp(0.0, 1.0).toDouble();
    final pRare = probs[3].clamp(0.0, 1.0).toDouble();

    return RarityScoreResult(
      visualScore: computeWeightedScore(
        pCommon: pCommon,
        pRare: pRare,
        pEpic: pEpic,
        pLegendary: pLegendary,
      ),
      pCommon: pCommon,
      pRare: pRare,
      pEpic: pEpic,
      pLegendary: pLegendary,
      modelVersion: modelVersion,
    );
  }

  /// Converts packed RGB `[H, W, 3]` uint8 bytes into an `NCHW` `[1, 3, 224, 224]`
  /// `Float32List` normalized to `[0.0, 1.0]` without ImageNet mean/std, matching
  /// Ultralytics `classify_transforms(size=224)`.
  static Float32List rgbBytesToNchwFloat32(
    Uint8List rgbBytes, {
    required int width,
    required int height,
    int targetSize = modelInputSize,
  }) {
    if (width <= 0 || height <= 0 || rgbBytes.length < width * height * 3) {
      throw ArgumentError(
          'Invalid RGB buffer dimensions for tensor conversion');
    }

    final planeSize = targetSize * targetSize;
    final tensor = Float32List(3 * planeSize);

    for (var y = 0; y < targetSize; y++) {
      final srcY = (y * height ~/ targetSize).clamp(0, height - 1);
      for (var x = 0; x < targetSize; x++) {
        final srcX = (x * width ~/ targetSize).clamp(0, width - 1);
        final srcOffset = (srcY * width + srcX) * 3;
        final dstIdx = y * targetSize + x;

        tensor[dstIdx] = rgbBytes[srcOffset] / 255.0;
        tensor[planeSize + dstIdx] = rgbBytes[srcOffset + 1] / 255.0;
        tensor[2 * planeSize + dstIdx] = rgbBytes[srcOffset + 2] / 255.0;
      }
    }

    return tensor;
  }
}

/// Service that scores raw RGB photo pixels into a continuous `0..100` visual rarity score.
abstract class RarityScoreService {
  Future<RarityScoreResult> scoreRgbFrame({
    required Uint8List rgbBytes,
    required int width,
    required int height,
    PhotoFeatures? precomputedFeatures,
  });
}

/// Deterministic, credential-free fallback rarity scorer used in headless CI tests
/// or when native ONNX binaries are unavailable.
class ColorBaselineRarityScoreService implements RarityScoreService {
  const ColorBaselineRarityScoreService({
    this.extractor = const ColorFeatureExtractor(),
  });

  final ColorFeatureExtractor extractor;

  static double scoreFromFeatures(PhotoFeatures features) {
    final raw = (features.contrast * 0.45 +
            features.saturation * 0.40 +
            features.brightness * 0.15) *
        100.0;
    return raw.clamp(0.0, 100.0).toDouble();
  }

  @override
  Future<RarityScoreResult> scoreRgbFrame({
    required Uint8List rgbBytes,
    required int width,
    required int height,
    PhotoFeatures? precomputedFeatures,
  }) async {
    final features =
        precomputedFeatures ?? extractor.extractFromBytes(rgbBytes);
    final score = scoreFromFeatures(features);
    return RarityScoreResult(
      visualScore: score,
      pCommon: score < 30 ? 1.0 : 0.0,
      pRare: score >= 30 && score < 55 ? 1.0 : 0.0,
      pEpic: score >= 55 && score < 80 ? 1.0 : 0.0,
      pLegendary: score >= 80 ? 1.0 : 0.0,
      modelVersion: 'color-v0',
    );
  }
}
