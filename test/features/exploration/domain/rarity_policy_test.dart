import 'package:flutter_test/flutter_test.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';
import 'package:photalchemy/features/cards/domain/photo_analysis.dart';
import 'package:photalchemy/features/exploration/domain/rarity_policy.dart';

void main() {
  const policy = RarityPolicy(repeatDecayThreshold: 4, maxExplorationBonus: 15);

  group('CoarseLocation', () {
    test('quantizes coordinates to ~1.1km cell grid', () {
      final loc1 = CoarseLocation.fromCoordinates(38.720845, 35.482619);
      final loc2 = CoarseLocation.fromCoordinates(38.724999, 35.484999);

      expect(loc1.cellKey, '38.72:35.48');
      expect(loc2.cellKey, '38.72:35.48');
      expect(loc1, equals(loc2));
      expect(loc1.hashCode, equals(loc2.hashCode));
    });
  });

  group('RarityPolicy mathematical score & location composition', () {
    final vibrant =
        PhotoFeatures(brightness: 0.9, saturation: 0.9, contrast: 0.9);
    final muted =
        PhotoFeatures(brightness: 0.2, saturation: 0.2, contrast: 0.2);

    test('uses pure visual score when permission is denied or opted out', () {
      final deniedEval = policy.evaluateScore(
        visualScore: 62.0,
        permission: LocationPermission.denied,
        location: CoarseLocation.fromCoordinates(38.72, 35.48),
      );
      expect(deniedEval.locationModifier, 0.0);
      expect(deniedEval.finalScore, 62.0);
      expect(deniedEval.rarity, CardRarity.rare);

      final optedOut = policy.determineRarity(
        features: muted,
        permission: LocationPermission.optedOut,
      );
      expect(optedOut, CardRarity.common);
    });

    test(
        'adds mathematical exploration bonus onto YOLO visual score in fresh cell',
        () {
      final loc = CoarseLocation.fromCoordinates(41.01, 28.97);
      // Base YOLO score 68.0 (rare) + fresh cell bonus (+15.0) = 83.0 -> epic
      final eval = policy.evaluateScore(
        visualScore: 68.0,
        permission: LocationPermission.granted,
        location: loc,
        cellCaptureCounts: const {},
      );

      expect(eval.locationModifier, closeTo(15.0, 0.001));
      expect(eval.finalScore, closeTo(83.0, 0.001));
      expect(eval.rarity, CardRarity.epic);
    });

    test('anti-farming decay reduces score into common when threshold exceeded',
        () {
      final loc = CoarseLocation.fromCoordinates(41.01, 28.97);
      final decayed = policy.determineRarity(
        features: vibrant,
        visualScore: 95.0,
        permission: LocationPermission.granted,
        location: loc,
        cellCaptureCounts: {'41.01:28.97': 4},
      );

      expect(decayed, equals(CardRarity.common));
    });

    test('gallery selection completely bypasses location bonus and decay', () {
      final loc = CoarseLocation.fromCoordinates(41.01, 28.97);

      // Even in a fresh cell (0 captures), gallery receives +0 location bonus
      final freshGallery = policy.evaluateScore(
        visualScore: 70.0,
        permission: LocationPermission.granted,
        location: loc,
        cellCaptureCounts: const {},
        isFromGallery: true,
      );
      expect(freshGallery.locationModifier, 0.0);
      expect(freshGallery.finalScore, 70.0);
      expect(freshGallery.rarity, CardRarity.rare);

      // Even in a depleted cell (10 captures), gallery uses pure YOLO visual score
      final depletedGallery = policy.evaluateScore(
        visualScore: 85.0,
        permission: LocationPermission.granted,
        location: loc,
        cellCaptureCounts: {'41.01:28.97': 10},
        isFromGallery: true,
      );
      expect(depletedGallery.locationModifier, 0.0);
      expect(depletedGallery.finalScore, 85.0);
      expect(depletedGallery.rarity, CardRarity.epic);
    });
  });
}
