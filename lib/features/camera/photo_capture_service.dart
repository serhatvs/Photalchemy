import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

/// Origin of a photo selected for card transmutation.
enum PhotoSourceType { camera, gallery }

/// In-memory sanitized RGB pixel frame stripped of all EXIF, GPS, and file metadata.
class CapturedPhotoFrame {
  CapturedPhotoFrame({
    required this.rgbBytes,
    required this.width,
    required this.height,
    required this.source,
  }) {
    if (width <= 0 || height <= 0) {
      throw ArgumentError('Frame dimensions must be positive');
    }
    if (rgbBytes.length != width * height * 3) {
      throw ArgumentError(
        'Expected ${width * height * 3} packed RGB bytes, got ${rgbBytes.length}',
      );
    }
  }

  final Uint8List rgbBytes;
  final int width;
  final int height;
  final PhotoSourceType source;

  bool get isFromGallery => source == PhotoSourceType.gallery;
}

/// Decodes encoded image files (JPEG/PNG/WebP) strictly in memory, center-crops
/// and resizes to [targetSize]x[targetSize], and copies only raw RGB pixel channels
/// so 100% of EXIF/GPS/timestamp metadata is discarded.
class PhotoDecoder {
  const PhotoDecoder._();

  static const int defaultInputSize = 224;
  static const int maxEncodedBytes = 20 * 1024 * 1024; // 20 MB safety bound
  static const int maxImageDimension = 4096;
  static const int maxImagePixels = 12 * 1024 * 1024;

  static CapturedPhotoFrame decodeAndSanitize(
    Uint8List encodedBytes, {
    required PhotoSourceType source,
    int targetSize = defaultInputSize,
  }) {
    if (encodedBytes.isEmpty) {
      throw const FormatException('Image payload cannot be empty');
    }
    if (encodedBytes.length > maxEncodedBytes) {
      throw const FormatException('Image exceeds 20 MB maximum size');
    }

    final decoder = img.findDecoderForData(encodedBytes);
    final info = decoder?.startDecode(encodedBytes);
    if (info == null) {
      throw const FormatException('Unsupported or corrupted image bytes');
    }

    if (info.width <= 0 ||
        info.height <= 0 ||
        info.width > maxImageDimension ||
        info.height > maxImageDimension ||
        info.width > maxImagePixels ~/ info.height) {
      throw const FormatException('Image dimensions exceed the maximum size');
    }

    final decoded = decoder!.decodeFrame(0);
    if (decoded == null) {
      throw const FormatException('Unsupported or corrupted image bytes');
    }

    final resized = img.copyResizeCropSquare(
      decoded,
      size: targetSize,
      interpolation: img.Interpolation.linear,
    );

    final packedRgb = Uint8List(targetSize * targetSize * 3);
    var offset = 0;
    for (var y = 0; y < targetSize; y++) {
      for (var x = 0; x < targetSize; x++) {
        final pixel = resized.getPixel(x, y);
        packedRgb[offset++] = pixel.r.toInt().clamp(0, 255);
        packedRgb[offset++] = pixel.g.toInt().clamp(0, 255);
        packedRgb[offset++] = pixel.b.toInt().clamp(0, 255);
      }
    }

    return CapturedPhotoFrame(
      rgbBytes: packedRgb,
      width: targetSize,
      height: targetSize,
      source: source,
    );
  }
}

/// Abstraction over platform camera capture and system gallery picker.
abstract class PhotoCaptureService {
  Future<CapturedPhotoFrame?> captureFromCamera();

  Future<CapturedPhotoFrame?> pickFromGallery();
}

/// Live mobile implementation backed by [ImagePicker] (system camera & Android
/// privacy-preserving Photo Picker). Never persists raw photos or reads EXIF.
class DevicePhotoCaptureService implements PhotoCaptureService {
  DevicePhotoCaptureService({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<CapturedPhotoFrame?> captureFromCamera() =>
      _pickAndSanitize(ImageSource.camera, PhotoSourceType.camera);

  @override
  Future<CapturedPhotoFrame?> pickFromGallery() =>
      _pickAndSanitize(ImageSource.gallery, PhotoSourceType.gallery);

  Future<CapturedPhotoFrame?> _pickAndSanitize(
    ImageSource imageSource,
    PhotoSourceType frameSource,
  ) async {
    final file = await _picker.pickImage(
      source: imageSource,
      maxWidth: 1024,
      maxHeight: 1024,
      requestFullMetadata: false,
    );
    if (file == null) return null;
    final encodedBytes = await file.readAsBytes();
    return PhotoDecoder.decodeAndSanitize(
      encodedBytes,
      source: frameSource,
    );
  }
}

/// Deterministic in-memory frame generator for headless CI tests and fallback demos.
class SimulatedPhotoCaptureService implements PhotoCaptureService {
  SimulatedPhotoCaptureService({this.frameSize = 4});

  final int frameSize;
  int _sceneIndex = 0;

  @override
  Future<CapturedPhotoFrame?> captureFromCamera() async {
    return _buildSceneFrame(PhotoSourceType.camera);
  }

  @override
  Future<CapturedPhotoFrame?> pickFromGallery() async {
    return _buildSceneFrame(PhotoSourceType.gallery);
  }

  CapturedPhotoFrame _buildSceneFrame(PhotoSourceType source) {
    final scene = _sceneIndex % 4;
    _sceneIndex += 1;

    final totalPixels = frameSize * frameSize;
    final bytes = Uint8List(totalPixels * 3);

    for (var i = 0; i < totalPixels; i++) {
      final offset = i * 3;
      switch (scene) {
        case 0:
          // Bright sunlit scene -> attack
          final isEven = i.isEven;
          bytes[offset] = isEven ? 245 : 250;
          bytes[offset + 1] = isEven ? 220 : 210;
          bytes[offset + 2] = isEven ? 140 : 130;
        case 1:
          // Calm neutral indoor scene -> defense
          final isEven = i.isEven;
          bytes[offset] = isEven ? 110 : 115;
          bytes[offset + 1] = isEven ? 120 : 125;
          bytes[offset + 2] = isEven ? 130 : 135;
        case 2:
          // Vivid saturated neon scene -> stun
          final isEven = i.isEven;
          bytes[offset] = isEven ? 10 : 15;
          bytes[offset + 1] = isEven ? 200 : 195;
          bytes[offset + 2] = isEven ? 30 : 25;
        default:
          // High-contrast shadow/highlight scene -> reflect
          final isEven = i.isEven;
          bytes[offset] = isEven ? 0 : 255;
          bytes[offset + 1] = isEven ? 0 : 255;
          bytes[offset + 2] = isEven ? 0 : 255;
      }
    }

    return CapturedPhotoFrame(
      rgbBytes: bytes,
      width: frameSize,
      height: frameSize,
      source: source,
    );
  }
}
