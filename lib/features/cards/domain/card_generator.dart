import 'dart:typed_data';
import 'color_feature_extractor.dart';
import 'game_card.dart';
import 'photo_analysis.dart';

/// Deterministic card archetype and bounded strength generator.
///
/// Card archetype (`attack`, `defense`, `stun`, `reflect`) is determined strictly
/// from color features, while [rarity] comes from the YOLO mathematical score +
/// local location policy pipeline.
class CardGenerator {
  const CardGenerator({this.version = 'color-v0'});

  final String version;

  GameCard generate({
    required String id,
    required String ownerId,
    required PhotoFeatures features,
    required CardRarity rarity,
    String? generationVersionOverride,
  }) {
    final CardType type;
    if (features.contrast >= 0.6) {
      type = CardType.reflect;
    } else if (features.brightness >= 0.65) {
      type = CardType.attack;
    } else if (features.saturation >= 0.65) {
      type = CardType.stun;
    } else {
      type = CardType.defense;
    }

    final score = (4 * features.brightness +
            3 * features.saturation +
            2 * features.contrast)
        .round();
    final strength = (1 + score + rarity.index).clamp(1, 10).toInt();

    return GameCard(
      id: id,
      ownerId: ownerId,
      type: type,
      rarity: rarity,
      stats: CardStats(strength: strength),
      generationVersion: generationVersionOverride ?? version,
    );
  }

  /// Convenience method that extracts color features and creates a card in one step.
  GameCard generateFromBytes({
    required String id,
    required String ownerId,
    required Uint8List bytes,
    required CardRarity rarity,
    int bytesPerPixel = 3,
    ColorFeatureExtractor extractor = const ColorFeatureExtractor(),
    String? generationVersionOverride,
  }) {
    final features = extractor.extractFromBytes(
      bytes,
      bytesPerPixel: bytesPerPixel,
    );
    return generate(
      id: id,
      ownerId: ownerId,
      features: features,
      rarity: rarity,
      generationVersionOverride: generationVersionOverride,
    );
  }
}
