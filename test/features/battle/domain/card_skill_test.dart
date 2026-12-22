import 'package:flutter_test/flutter_test.dart';
import 'package:photalchemy/features/battle/domain/card_skill.dart';
import 'package:photalchemy/features/cards/domain/game_card.dart';

void main() {
  group('BattleCardSkillSet', () {
    test(
        'provides exactly 3 skills (Attack, Defend, Card-Specific) for all 4 archetypes',
        () {
      const expectedSpecials = <CardType, (String, CardType)>{
        CardType.attack: ('FLAME SLASH', CardType.attack),
        CardType.defense: ('IRON AEGIS', CardType.defense),
        CardType.stun: ('SOLAR STUN', CardType.stun),
        CardType.reflect: ('MIRROR WARD', CardType.reflect),
      };

      for (final type in CardType.values) {
        final card = GameCard(
          id: 'test-${type.name}',
          ownerId: 'player',
          type: type,
          rarity: CardRarity.epic,
          stats: const CardStats(strength: 9),
          generationVersion: 'yolo-v1',
        );

        final skills = BattleCardSkillSet.forCard(card);
        expect(skills, hasLength(3));
        expect(skills[0].slot, BattleSkillSlot.basicAttack);
        expect(skills[0].name, 'ATTACK');
        expect(skills[0].action.cardType, CardType.attack);

        expect(skills[1].slot, BattleSkillSlot.basicDefend);
        expect(skills[1].name, 'DEFEND');
        expect(skills[1].action.cardType, CardType.defense);

        final (expectedName, expectedType) = expectedSpecials[type]!;
        expect(skills[2].slot, BattleSkillSlot.cardSpecial);
        expect(skills[2].name, expectedName);
        expect(skills[2].action.cardType, expectedType);

        for (final skill in skills) {
          expect(skill.action.strength, inInclusiveRange(1, 10));
        }
      }
    });
  });
}
