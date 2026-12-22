import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';

/// Official pixel-art frame & portrait backdrop metadata for each [CardRarity].
class PhotalchemyRarityStyle {
  const PhotalchemyRarityStyle({
    required this.rarity,
    required this.label,
    required this.frameAsset,
    required this.accentColor,
  });

  final CardRarity rarity;
  final String label;
  final String frameAsset;
  final Color accentColor;

  static const PhotalchemyRarityStyle common = PhotalchemyRarityStyle(
    rarity: CardRarity.common,
    label: 'COMMON',
    frameAsset: 'assets/images/cards/frame_common.png',
    accentColor: Color(0xFFB6C2D9),
  );

  static const PhotalchemyRarityStyle uncommon = PhotalchemyRarityStyle(
    rarity: CardRarity.uncommon,
    label: 'UNCOMMON',
    frameAsset: 'assets/images/cards/frame_uncommon.png',
    accentColor: Color(0xFFD08C4E),
  );

  static const PhotalchemyRarityStyle rare = PhotalchemyRarityStyle(
    rarity: CardRarity.rare,
    label: 'RARE',
    frameAsset: 'assets/images/cards/frame_rare.png',
    accentColor: Color(0xFF4AA3FF),
  );

  static const PhotalchemyRarityStyle epic = PhotalchemyRarityStyle(
    rarity: CardRarity.epic,
    label: 'EPIC',
    frameAsset: 'assets/images/cards/frame_epic.png',
    accentColor: Color(0xFFF5C138),
  );

  static const List<PhotalchemyRarityStyle> all = [
    common,
    uncommon,
    rare,
    epic,
  ];

  static PhotalchemyRarityStyle forRarity(CardRarity rarity) {
    switch (rarity) {
      case CardRarity.common:
        return common;
      case CardRarity.uncommon:
        return uncommon;
      case CardRarity.rare:
        return rare;
      case CardRarity.epic:
        return epic;
    }
  }
}

/// Official pixel-art character and asset metadata for each [CardType].
class PhotalchemyCharacter {
  const PhotalchemyCharacter({
    required this.type,
    required this.title,
    required this.characterAsset,
    required this.cardAsset,
    required this.iconAsset,
    required this.accentColor,
  });

  final CardType type;
  final String title;
  final String characterAsset;
  final String cardAsset;
  final String iconAsset;
  final Color accentColor;

  static const PhotalchemyCharacter striker = PhotalchemyCharacter(
    type: CardType.attack,
    title: 'Striker',
    characterAsset: 'assets/images/cards/char_attack.png',
    cardAsset: 'assets/images/cards/card_attack.png',
    iconAsset: 'assets/icons/icon_attack.png',
    accentColor: Color(0xFFB6C2D9),
  );

  static const PhotalchemyCharacter warden = PhotalchemyCharacter(
    type: CardType.defense,
    title: 'Warden',
    characterAsset: 'assets/images/cards/char_defense.png',
    cardAsset: 'assets/images/cards/card_defense.png',
    iconAsset: 'assets/icons/icon_defense.png',
    accentColor: Color(0xFFB8723A),
  );

  static const PhotalchemyCharacter flare = PhotalchemyCharacter(
    type: CardType.stun,
    title: 'Flare',
    characterAsset: 'assets/images/cards/char_stun.png',
    cardAsset: 'assets/images/cards/card_stun.png',
    iconAsset: 'assets/icons/icon_stun.png',
    accentColor: Color(0xFFF5C138),
  );

  static const PhotalchemyCharacter mirage = PhotalchemyCharacter(
    type: CardType.reflect,
    title: 'Mirage',
    characterAsset: 'assets/images/cards/char_reflect.png',
    cardAsset: 'assets/images/cards/card_reflect.png',
    iconAsset: 'assets/icons/icon_cauldron.png',
    accentColor: Color(0xFF3B8CE6),
  );

  static const List<PhotalchemyCharacter> all = [
    striker,
    warden,
    flare,
    mirage,
  ];

  static PhotalchemyCharacter forType(CardType type) {
    switch (type) {
      case CardType.attack:
        return striker;
      case CardType.defense:
        return warden;
      case CardType.stun:
        return flare;
      case CardType.reflect:
        return mirage;
    }
  }
}

/// Computes an exact physical-pixel-aligned logical size for 64x96 pixel cards
/// whenever at least 1x physical scale fits, eliminating mixel distortion and
/// border warping on low-resolution assets.
Size _snapCardSize(BoxConstraints constraints, double dpr) {
  final safeDpr = dpr > 0 ? dpr : 1.0;
  final maxPhysW = constraints.hasBoundedWidth
      ? constraints.maxWidth * safeDpr
      : double.infinity;
  final maxPhysH = constraints.hasBoundedHeight
      ? constraints.maxHeight * safeDpr
      : double.infinity;

  if (!maxPhysW.isFinite && !maxPhysH.isFinite) {
    return Size(128.0 / safeDpr, 192.0 / safeDpr);
  }

  final rawScale = math.min(maxPhysW / 64.0, maxPhysH / 96.0);
  if (rawScale >= 1.0) {
    final intScale = rawScale.floor().clamp(1, 20);
    return Size((64 * intScale) / safeDpr, (96 * intScale) / safeDpr);
  }

  // Fallback for ultra-small viewports (< 64px wide): maintain strict 64:96 ratio.
  final logicalW = constraints.hasBoundedWidth
      ? constraints.maxWidth
      : constraints.maxHeight * (64.0 / 96.0);
  final logicalH = constraints.hasBoundedHeight
      ? constraints.maxHeight
      : logicalW * (96.0 / 64.0);
  final fittedW = math.min(logicalW, logicalH * (64.0 / 96.0));
  return Size(fittedW, fittedW * (96.0 / 64.0));
}

/// Renders an official 64x96 pixel-art character card by compositing the
/// [CardRarity] frame & portrait backdrop beneath the [CardType] character
/// sprite, snapped to exact integer physical pixel multiples with nearest-
/// neighbor scaling and an optional overlay inside the lower dark purple plate.
class PhotalchemyCardFrame extends StatelessWidget {
  const PhotalchemyCardFrame({
    super.key,
    required this.type,
    this.rarity = CardRarity.common,
    this.width,
    this.bottomPlateChild,
    this.isHighlighted = false,
    this.onTap,
  });

  final CardType type;
  final CardRarity rarity;
  final double? width;
  final Widget? bottomPlateChild;
  final bool isHighlighted;
  final VoidCallback? onTap;

  Widget _buildSnappedCard(
    PhotalchemyCharacter character,
    PhotalchemyRarityStyle rarityStyle,
    BoxConstraints constraints,
    double dpr,
  ) {
    final snapped = _snapCardSize(constraints, dpr);
    final w = snapped.width;
    final h = snapped.height;
    return Center(
      child: SizedBox(
        width: w,
        height: h,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: isHighlighted
              ? BoxDecoration(
                  border: Border.all(
                    color: const Color(0xFFF5C138),
                    width: 2,
                  ),
                )
              : const BoxDecoration(),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                rarityStyle.frameAsset,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.none,
              ),
              Image.asset(
                character.characterAsset,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.none,
              ),
              if (bottomPlateChild != null)
                Positioned(
                  left: w * 0.21,
                  right: w * 0.21,
                  top: h * 0.67,
                  bottom: h * 0.14,
                  child: bottomPlateChild!,
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final character = PhotalchemyCharacter.forType(type);
    final rarityStyle = PhotalchemyRarityStyle.forRarity(rarity);
    final dpr = MediaQuery.devicePixelRatioOf(context);

    final content = width != null
        ? _buildSnappedCard(
            character,
            rarityStyle,
            BoxConstraints(maxWidth: width!),
            dpr,
          )
        : LayoutBuilder(
            builder: (context, constraints) =>
                _buildSnappedCard(character, rarityStyle, constraints, dpr),
          );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// Renders the official 64x96 face-down enemy card back with integer-pixel snap.
class PhotalchemyCardBack extends StatelessWidget {
  const PhotalchemyCardBack({super.key});

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final snapped = _snapCardSize(constraints, dpr);
        return Center(
          child: SizedBox(
            width: snapped.width,
            height: snapped.height,
            child: Image.asset(
              'assets/images/cards/card_back.png',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.none,
            ),
          ),
        );
      },
    );
  }
}

/// Empty pixel-art card slot matching the purple/slate unfilled frames in the
/// Alchemist Deck mockup (`16.22.02 (1).jpeg`).
class PhotalchemyEmptyCardSlot extends StatelessWidget {
  const PhotalchemyEmptyCardSlot({
    super.key,
    this.borderColor = const Color(0xFF6B2C91),
  });

  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final snapped = _snapCardSize(constraints, dpr);
        final w = snapped.width;
        final h = snapped.height;
        return Center(
          child: Container(
            width: w,
            height: h,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1429),
              border: Border.all(color: borderColor, width: 2),
            ),
            child: Column(
              children: [
                Expanded(
                  flex: 6,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF141020),
                      border: Border.all(
                        color: borderColor.withAlpha(140),
                        width: 1,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  flex: 3,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1D1730),
                      border: Border.all(
                        color: borderColor.withAlpha(120),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
