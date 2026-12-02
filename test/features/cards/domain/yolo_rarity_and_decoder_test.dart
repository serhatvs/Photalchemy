import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:photalchemy/features/camera/photo_capture_service.dart';
import 'package:photalchemy/features/cards/data/onnx_rarity_score_service.dart';
import 'package:photalchemy/features/cards/domain/rarity_score_service.dart';

void main() {
  group('RarityScoreMath (YOLO11n-cls mathematical score)', () {
    test(
        'maps Ultralytics alphabetical class probabilities {Common, Epic, Legendary, Rare} to 0..100 score',
        () {
      // Index order from rarity_model.onnx: 0=Common(10), 1=Epic(75), 2=Legendary(100), 3=Rare(40)
      expect(
        RarityScoreMath.fromUltralyticsProbs([1.0, 0.0, 0.0, 0.0]).visualScore,
        closeTo(10.0, 1e-6),
      );
      expect(
        RarityScoreMath.fromUltralyticsProbs([0.0, 1.0, 0.0, 0.0]).visualScore,
        closeTo(75.0, 1e-6),
      );
      expect(
        RarityScoreMath.fromUltralyticsProbs([0.0, 0.0, 1.0, 0.0]).visualScore,
        closeTo(100.0, 1e-6),
      );
      expect(
        RarityScoreMath.fromUltralyticsProbs([0.0, 0.0, 0.0, 1.0]).visualScore,
        closeTo(40.0, 1e-6),
      );

      final mixed = RarityScoreMath.fromUltralyticsProbs([0.2, 0.3, 0.1, 0.4]);
      // 0.2*10 + 0.4*40 + 0.3*75 + 0.1*100 = 2 + 16 + 22.5 + 10 = 50.5
      expect(mixed.visualScore, closeTo(50.5, 1e-6));
    });

    test(
        'converts packed RGB bytes to planar NCHW [1, 3, 224, 224] float32 in [0, 1]',
        () {
      final rgb = Uint8List.fromList([255, 128, 0]);
      final tensor = RarityScoreMath.rgbBytesToNchwFloat32(
        rgb,
        width: 1,
        height: 1,
        targetSize: 224,
      );

      const plane = 224 * 224;
      expect(tensor.length, 3 * plane);
      expect(tensor[0], closeTo(1.0, 1e-6));
      expect(tensor[plane], closeTo(128 / 255.0, 1e-5));
      expect(tensor[2 * plane], closeTo(0.0, 1e-6));
    });
  });

  group('PhotoDecoder EXIF stripping & sanitization', () {
    test('decodes JPEG with EXIF into raw 224x224 RGB bytes with zero metadata',
        () {
      final sourceImage = img.Image(width: 300, height: 200);
      sourceImage.exif.imageIfd['Software'] = 'SensitiveCameraApp';
      for (var y = 0; y < 200; y++) {
        for (var x = 0; x < 300; x++) {
          sourceImage.setPixelRgb(x, y, 200, 100, 50);
        }
      }
      final jpegBytes = Uint8List.fromList(img.encodeJpg(sourceImage));

      final sanitized = PhotoDecoder.decodeAndSanitize(
        jpegBytes,
        source: PhotoSourceType.gallery,
      );

      expect(sanitized.width, 224);
      expect(sanitized.height, 224);
      expect(sanitized.isFromGallery, isTrue);
      expect(sanitized.rgbBytes.length, 224 * 224 * 3);
    });

    test('rejects empty or corrupted image bytes cleanly', () {
      expect(
        () => PhotoDecoder.decodeAndSanitize(
          Uint8List(0),
          source: PhotoSourceType.gallery,
        ),
        throwsFormatException,
      );
      expect(
        () => PhotoDecoder.decodeAndSanitize(
          Uint8List.fromList([1, 2, 3, 4, 5]),
          source: PhotoSourceType.camera,
        ),
        throwsFormatException,
      );
    });
  });

  group('OnnxRarityScoreService headless fallback', () {
    test(
        'falls back cleanly to ColorBaselineRarityScoreService in headless test VM',
        () async {
      final service = OnnxRarityScoreService();
      final rgb = Uint8List.fromList(
          [240, 200, 50, 20, 30, 40, 250, 210, 60, 10, 20, 30]);
      final result = await service.scoreRgbFrame(
        rgbBytes: rgb,
        width: 2,
        height: 2,
      );

      expect(result.visualScore, inInclusiveRange(0.0, 100.0));
      await service.dispose();
    });
  });
}
