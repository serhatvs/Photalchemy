import 'dart:typed_data';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import 'package:photalchemy/features/cards/domain/photo_analysis.dart';
import 'package:photalchemy/features/cards/domain/rarity_score_service.dart';

/// Runs the fine-tuned Ultralytics YOLO11n-cls model (`assets/models/rarity_model.onnx`)
/// completely on-device to produce a `0..100` visual rarity score.
///
/// Falls back cleanly to [ColorBaselineRarityScoreService] if the native ONNX
/// runtime is unavailable (e.g., headless Dart test runner).
class OnnxRarityScoreService implements RarityScoreService {
  OnnxRarityScoreService({
    this.assetPath = 'assets/models/rarity_model.onnx',
    RarityScoreService fallback = const ColorBaselineRarityScoreService(),
  }) : _fallback = fallback;

  final String assetPath;
  final RarityScoreService _fallback;

  OrtSession? _session;
  bool _sessionFailed = false;

  Future<OrtSession?> _ensureSession() async {
    if (_session != null) return _session;
    if (_sessionFailed) return null;
    try {
      final ort = OnnxRuntime();
      _session = await ort.createSessionFromAsset(assetPath);
      return _session;
    } catch (_) {
      _sessionFailed = true;
      return null;
    }
  }

  @override
  Future<RarityScoreResult> scoreRgbFrame({
    required Uint8List rgbBytes,
    required int width,
    required int height,
    PhotoFeatures? precomputedFeatures,
  }) async {
    final session = await _ensureSession();
    if (session == null) {
      return _fallback.scoreRgbFrame(
        rgbBytes: rgbBytes,
        width: width,
        height: height,
        precomputedFeatures: precomputedFeatures,
      );
    }

    OrtValue? inputTensor;
    Map<String, OrtValue>? outputs;
    try {
      final nchw = RarityScoreMath.rgbBytesToNchwFloat32(
        rgbBytes,
        width: width,
        height: height,
      );
      inputTensor = await OrtValue.fromList(
        nchw,
        const [
          1,
          3,
          RarityScoreMath.modelInputSize,
          RarityScoreMath.modelInputSize,
        ],
      );
      outputs = await session.run({'images': inputTensor});
      final outputTensor = outputs['output0'] ?? outputs.values.first;
      final rawList = await outputTensor.asFlattenedList();
      final probs = rawList.map((e) => (e as num).toDouble()).toList();
      return RarityScoreMath.fromUltralyticsProbs(
        probs,
        modelVersion: 'yolo11n-cls-onnx',
      );
    } catch (_) {
      return _fallback.scoreRgbFrame(
        rgbBytes: rgbBytes,
        width: width,
        height: height,
        precomputedFeatures: precomputedFeatures,
      );
    } finally {
      await inputTensor?.dispose();
      if (outputs != null) {
        for (final value in outputs.values) {
          await value.dispose();
        }
      }
    }
  }

  Future<void> dispose() async {
    final active = _session;
    _session = null;
    await active?.close();
  }
}
