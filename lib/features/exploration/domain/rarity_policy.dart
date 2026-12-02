import 'dart:math' as math;
import 'package:photalchemy/features/cards/domain/game_card.dart';
import 'package:photalchemy/features/cards/domain/photo_analysis.dart';
import 'package:photalchemy/features/cards/domain/rarity_score_service.dart';

enum LocationPermission { granted, denied, optedOut }

/// Coarse geohash-like cell coordinate (~1.1km grid at equator).
///
/// Used strictly in local in-app memory when the user explicitly opts in;
/// never transmitted to or stored in Cloud Firestore (KVKK compliance).
class CoarseLocation {
  const CoarseLocation({required this.latitude, required this.longitude});

  factory CoarseLocation.fromCoordinates(double lat, double lon) {
    final coarseLat = (lat * 100).round() / 100.0;
    final coarseLon = (lon * 100).round() / 100.0;
    return CoarseLocation(latitude: coarseLat, longitude: coarseLon);
  }

  final double latitude;
  final double longitude;

  String get cellKey =>
      '${latitude.toStringAsFixed(2)}:${longitude.toStringAsFixed(2)}';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CoarseLocation &&
          runtimeType == other.runtimeType &&
          latitude == other.latitude &&
          longitude == other.longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'CoarseLocation($cellKey)';
}

/// Detailed mathematical rarity evaluation combining the `0..100` visual rarity
/// score (from on-device YOLO ONNX or fallback) with local location modifiers.
class RarityEvaluation {
  const RarityEvaluation({
    required this.visualScore,
    required this.locationModifier,
    required this.finalScore,
    required this.rarity,
  });

  final double visualScore;
  final double locationModifier;
  final double finalScore;
  final CardRarity rarity;
}

/// Computes card rarity via a continuous `0..100` mathematical score so that
/// on-device YOLO visual scoring and local location bonuses/anti-farming decay
/// compose cleanly without overriding each other.
class RarityPolicy {
  const RarityPolicy({
    this.repeatDecayThreshold = 4,
    this.maxExplorationBonus = 15.0,
  });

  /// Maximum captures in the same local ~1.1km cell before anti-farming decay applies.
  final int repeatDecayThreshold;

  /// Maximum bonus points added to the `0..100` visual score in a fresh cell.
  final double maxExplorationBonus;

  static CardRarity rarityFromScore(double finalScore) {
    if (finalScore >= 80.0) {
      return CardRarity.epic;
    } else if (finalScore >= 55.0) {
      return CardRarity.rare;
    } else if (finalScore >= 30.0) {
      return CardRarity.uncommon;
    } else {
      return CardRarity.common;
    }
  }

  /// Evaluates the `0..100` visual score alongside local location modifiers.
  ///
  /// - When [isFromGallery] is `true`, location is completely bypassed
  ///   (`locationModifier = 0`, no bonus, no cell counter interaction).
  /// - When [permission] is not [LocationPermission.granted] or [location] is
  ///   `null`, `locationModifier = 0` (`finalScore = visualScore`).
  /// - When opted-in location is active and `capturesInCell >= repeatDecayThreshold`,
  ///   anti-farming decay scales the score into the `common` band (`< 30`).
  /// - Otherwise, a fresh-sector bonus (`+maxExplorationBonus` decaying linearly
  ///   toward 0 as captures approach `repeatDecayThreshold`) is added.
  RarityEvaluation evaluateScore({
    required double visualScore,
    required LocationPermission permission,
    CoarseLocation? location,
    Map<String, int> cellCaptureCounts = const {},
    bool isFromGallery = false,
  }) {
    final base = visualScore.isFinite ? visualScore.clamp(0.0, 100.0) : 10.0;

    if (isFromGallery ||
        permission != LocationPermission.granted ||
        location == null) {
      return RarityEvaluation(
        visualScore: base,
        locationModifier: 0.0,
        finalScore: base,
        rarity: rarityFromScore(base),
      );
    }

    final capturesInCell = cellCaptureCounts[location.cellKey] ?? 0;
    if (capturesInCell >= repeatDecayThreshold) {
      final decayed = math.min(base * 0.25, 29.0);
      return RarityEvaluation(
        visualScore: base,
        locationModifier: decayed - base,
        finalScore: decayed,
        rarity: CardRarity.common,
      );
    }

    final freshnessRatio = repeatDecayThreshold <= 0
        ? 0.0
        : (repeatDecayThreshold - capturesInCell) / repeatDecayThreshold;
    final bonus = maxExplorationBonus * freshnessRatio;
    final finalScore = (base + bonus).clamp(0.0, 100.0).toDouble();

    return RarityEvaluation(
      visualScore: base,
      locationModifier: finalScore - base,
      finalScore: finalScore,
      rarity: rarityFromScore(finalScore),
    );
  }

  CardRarity determineRarity({
    required PhotoFeatures features,
    double? visualScore,
    required LocationPermission permission,
    CoarseLocation? location,
    Map<String, int> cellCaptureCounts = const {},
    bool isFromGallery = false,
    math.Random? random,
  }) {
    final resolvedVisualScore = visualScore ??
        ColorBaselineRarityScoreService.scoreFromFeatures(features);
    return evaluateScore(
      visualScore: resolvedVisualScore,
      permission: permission,
      location: location,
      cellCaptureCounts: cellCaptureCounts,
      isFromGallery: isFromGallery,
    ).rarity;
  }
}
