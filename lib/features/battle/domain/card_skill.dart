import 'package:flutter/material.dart';
import 'package:photalchemy/features/battle/domain/enemy_policy.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';

/// Slot classification for the 3 skills each active battle card possesses.
enum BattleSkillSlot { basicAttack, basicDefend, cardSpecial }

/// Executable battle move bound to the player's currently active [GameCard].
class BattleCardSkill {
  const BattleCardSkill({
    required this.slot,
    required this.name,
    required this.subtitle,
    required this.iconAsset,
    required this.accentColor,
    required this.action,
  });

  final BattleSkillSlot slot;
  final String name;
  final String subtitle;
  final String iconAsset;
  final Color accentColor;
  final LegalEnemyAction action;

  bool get isSpecial => slot == BattleSkillSlot.cardSpecial;
}

/// Builds the 3 skills for any active [GameCard]:
/// 1. Basic Attack (universal)
/// 2. Basic Defend (universal)
/// 3. Card-Specific Skill (unique per [CardType], stronger or tactical effect)
class BattleCardSkillSet {
  const BattleCardSkillSet._();

  static List<BattleCardSkill> forCard(GameCard card) {
    final atkStr = card.type == CardType.attack
        ? card.stats.strength.clamp(1, 10)
        : (card.stats.strength - 1).clamp(1, 10);
    final defStr = card.type == CardType.defense
        ? card.stats.strength.clamp(1, 10)
        : (card.stats.strength - 1).clamp(2, 10);

    final basicAttack = BattleCardSkill(
      slot: BattleSkillSlot.basicAttack,
      name: 'ATTACK',
      subtitle: '$atkStr DMG',
      iconAsset: 'assets/icons/icon_attack.png',
      accentColor: const Color(0xFFE57373),
      action: LegalEnemyAction(
        id: '${card.id}-attack',
        cardType: CardType.attack,
        strength: atkStr,
        effectDescription: 'Deal $atkStr damage',
      ),
    );

    final basicDefend = BattleCardSkill(
      slot: BattleSkillSlot.basicDefend,
      name: 'DEFEND',
      subtitle: '+$defStr SHIELD',
      iconAsset: 'assets/icons/icon_defense.png',
      accentColor: const Color(0xFF64B5F6),
      action: LegalEnemyAction(
        id: '${card.id}-defend',
        cardType: CardType.defense,
        strength: defStr,
        effectDescription: 'Gain $defStr shield',
      ),
    );

    final BattleCardSkill special;
    switch (card.type) {
      case CardType.attack:
        final spStr = (card.stats.strength + 2).clamp(1, 10);
        special = BattleCardSkill(
          slot: BattleSkillSlot.cardSpecial,
          name: 'FLAME SLASH',
          subtitle: '$spStr HEAVY DMG',
          iconAsset: 'assets/icons/icon_attack.png',
          accentColor: const Color(0xFFF5C138),
          action: LegalEnemyAction(
            id: '${card.id}-special',
            cardType: CardType.attack,
            strength: spStr,
            effectDescription: 'Deal $spStr heavy damage',
          ),
        );
      case CardType.defense:
        final spStr = (card.stats.strength + 2).clamp(1, 10);
        special = BattleCardSkill(
          slot: BattleSkillSlot.cardSpecial,
          name: 'IRON AEGIS',
          subtitle: '+$spStr FORTRESS',
          iconAsset: 'assets/icons/icon_defense.png',
          accentColor: const Color(0xFFD08C4E),
          action: LegalEnemyAction(
            id: '${card.id}-special',
            cardType: CardType.defense,
            strength: spStr,
            effectDescription: 'Gain $spStr fortress shield',
          ),
        );
      case CardType.stun:
        final spStr = card.stats.strength.clamp(1, 10);
        special = BattleCardSkill(
          slot: BattleSkillSlot.cardSpecial,
          name: 'SOLAR STUN',
          subtitle: 'STUN 1 TURN',
          iconAsset: 'assets/icons/icon_stun.png',
          accentColor: const Color(0xFFF5C138),
          action: LegalEnemyAction(
            id: '${card.id}-special',
            cardType: CardType.stun,
            strength: spStr,
            effectDescription: 'Stun opponent for 1 turn',
          ),
        );
      case CardType.reflect:
        final spStr = card.stats.strength.clamp(1, 10);
        special = BattleCardSkill(
          slot: BattleSkillSlot.cardSpecial,
          name: 'MIRROR WARD',
          subtitle: 'REFLECT ATK',
          iconAsset: 'assets/icons/icon_cauldron.png',
          accentColor: const Color(0xFF4AA3FF),
          action: LegalEnemyAction(
            id: '${card.id}-special',
            cardType: CardType.reflect,
            strength: spStr,
            effectDescription: 'Reflect incoming attack',
          ),
        );
    }

    return List.unmodifiable([basicAttack, basicDefend, special]);
  }
}
